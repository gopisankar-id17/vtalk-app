/**
 * WebRTC Signaling Server
 * Stack: Node.js + Socket.IO
 *
 * WHY A SIGNALING SERVER?
 * WebRTC peers cannot find each other or exchange connection metadata
 * (SDP offers/answers, ICE candidates) without an out-of-band channel.
 * This server is that channel — it relays messages between peers but
 * never touches the actual media stream (which goes P2P directly).
 *
 * SIGNALING ORDER (CRITICAL — violating this causes black screens / no audio):
 *   Caller:  createOffer → setLocalDescription → send offer
 *   Callee:  setRemoteDescription(offer) → createAnswer → setLocalDescription → send answer
 *   Caller:  setRemoteDescription(answer)
 *   Both:    exchange ICE candidates at any point after setLocalDescription
 */

'use strict';

const express = require('express');
const http = require('http');
const { Server } = require('socket.io');

// ─── Config ────────────────────────────────────────────────────────────────
const PORT = process.env.PORT || 3000;
const MAX_ROOM_SIZE = 2; // Pure P2P: exactly two participants

// ─── App & Server Setup ────────────────────────────────────────────────────
const app = express();
const httpServer = http.createServer(app);
const io = new Server(httpServer, {
  cors: { origin: '*', methods: ['GET', 'POST'] },
  pingInterval: 10000,  // Keep-alive ping every 10 s
  pingTimeout: 5000,    // Disconnect if no pong within 5 s
  transports: ['websocket', 'polling'], // Fallback to polling if WS blocked
});

// ─── Room State ────────────────────────────────────────────────────────────
// Map<roomId, Set<socketId>>
const rooms = new Map();

// ─── Health Check ──────────────────────────────────────────────────────────
app.get('/health', (_req, res) => res.json({ status: 'ok', rooms: rooms.size }));

// ─── Socket.IO Logic ───────────────────────────────────────────────────────
io.on('connection', (socket) => {
  console.log(`[+] Connected: ${socket.id}`);

  // ── JOIN ROOM ────────────────────────────────────────────────────────────
  // WHY: Both peers must be in the same named room so they can relay
  //      signaling messages without knowing each other's socket IDs.
  socket.on('join', ({ roomId }) => {
    if (!roomId || typeof roomId !== 'string') {
      socket.emit('error', { message: 'Invalid roomId' });
      return;
    }

    if (!rooms.has(roomId)) rooms.set(roomId, new Set());
    const room = rooms.get(roomId);

    if (room.size >= MAX_ROOM_SIZE) {
      socket.emit('room_full', { roomId });
      console.log(`[!] Room full: ${roomId}`);
      return;
    }

    room.add(socket.id);
    socket.join(roomId);
    socket.data.roomId = roomId;

    const peers = [...room].filter(id => id !== socket.id);

    // Tell the new joiner how many peers are already present.
    // WHY: The Flutter client uses `peer_joined` count to decide
    //      who should initiate the offer (first joiner = callee, second = caller).
    socket.emit('room_joined', {
      roomId,
      peerCount: peers.length,
      youAre: socket.id,
    });

    // Notify existing peer(s) that someone new joined.
    peers.forEach(peerId => {
      io.to(peerId).emit('peer_joined', { peerId: socket.id });
    });

    console.log(`[R] ${socket.id} joined room ${roomId} (${room.size}/${MAX_ROOM_SIZE})`);
  });

  // ── OFFER ────────────────────────────────────────────────────────────────
  // WHY: The caller (second peer) creates an SDP offer describing its media
  //      capabilities and sends it to the callee via this relay.
  socket.on('offer', ({ roomId, sdp, targetId }) => {
    console.log(`[O] offer from ${socket.id} → ${targetId || 'room'}`);
    const payload = { sdp, fromId: socket.id };
    if (targetId) {
      io.to(targetId).emit('offer', payload);
    } else {
      socket.to(roomId).emit('offer', payload);
    }
  });

  // ── ANSWER ───────────────────────────────────────────────────────────────
  // WHY: The callee responds with its own SDP answer so both sides agree
  //      on codecs, resolution, etc.
  socket.on('answer', ({ roomId, sdp, targetId }) => {
    console.log(`[A] answer from ${socket.id} → ${targetId || 'room'}`);
    const payload = { sdp, fromId: socket.id };
    if (targetId) {
      io.to(targetId).emit('answer', payload);
    } else {
      socket.to(roomId).emit('answer', payload);
    }
  });

  // ── ICE CANDIDATE ────────────────────────────────────────────────────────
  // WHY: ICE candidates represent possible network paths (local IP, STUN
  //      reflexive address, TURN relay address).  Both peers exchange all
  //      candidates; the ICE agent picks the best working pair.
  // COMMON MISTAKE: Dropping candidates because remote description isn't
  //      set yet.  The Flutter client queues them and applies after
  //      setRemoteDescription — see WebRTCService.
  socket.on('ice_candidate', ({ roomId, candidate, targetId }) => {
    const payload = { candidate, fromId: socket.id };
    if (targetId) {
      io.to(targetId).emit('ice_candidate', payload);
    } else {
      socket.to(roomId).emit('ice_candidate', payload);
    }
  });

  // ── LEAVE / DISCONNECT ───────────────────────────────────────────────────
  socket.on('leave', () => handleLeave(socket));
  socket.on('disconnect', (reason) => {
    console.log(`[-] Disconnected: ${socket.id} (${reason})`);
    handleLeave(socket);
  });
});

function handleLeave(socket) {
  const { roomId } = socket.data;
  if (!roomId) return;

  const room = rooms.get(roomId);
  if (room) {
    room.delete(socket.id);
    if (room.size === 0) rooms.delete(roomId);
  }

  // Notify remaining peer so it can tear down its PeerConnection.
  socket.to(roomId).emit('peer_left', { peerId: socket.id });
  socket.leave(roomId);
  socket.data.roomId = null;

  console.log(`[L] ${socket.id} left room ${roomId}`);
}

// ─── Start ─────────────────────────────────────────────────────────────────
httpServer.listen(PORT, () => {
  console.log(`Signaling server running on port ${PORT}`);
});