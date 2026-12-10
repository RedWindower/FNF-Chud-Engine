'use strict';

// Two-player room relay. The protocol is newline-delimited JSON over TCP.
const net = require('net');
const crypto = require('crypto');

const port = Number(process.env.PORT || 8000);
const host = process.env.HOST || '0.0.0.0';
if (!Number.isInteger(port) || port < 0 || port > 65535)
	throw new Error('PORT must be between 0 and 65535');

const rooms = new Map();
const maxRooms = 500;
const maxConnections = 1200;
const maxLine = 8192;
const idleTimeout = 120000;
let connections = 0;

function send(socket, value) {
	if (!socket.destroyed) {
		if (socket.writableLength > 65536) {
			socket.destroy();
			return;
		}
		socket.write(JSON.stringify(value) + '\n');
	}
}

function closeRoom(socket) {
	if (!socket.room)
		return;
	const room = rooms.get(socket.room);
	socket.room = null;
	if (!room)
		return;
	rooms.delete(room.code);
	for (const peer of [room.host, room.guest]) {
		if (peer && peer !== socket) {
			peer.room = null;
			send(peer, {type: 'peer_left'});
		}
	}
}

function createCode() {
	const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
	let code;
	do {
		const bytes = crypto.randomBytes(6);
		code = Array.from(bytes, b => alphabet[b % alphabet.length]).join('');
	} while (rooms.has(code));
	return code;
}

function handle(socket, msg) {
	if (!msg || typeof msg !== 'object' || Array.isArray(msg) || typeof msg.type !== 'string')
		throw new Error('Invalid message');
	if (msg.type === 'ping') {
		send(socket, {type: 'pong'});
		return;
	}
	if (!socket.room) {
		if (msg.type === 'list') {
			const available = [];
			for (const room of rooms.values()) {
				if (room.public && !room.guest)
					available.push({code: room.code});
				if (available.length >= 100)
					break;
			}
			send(socket, {type: 'rooms', rooms: available});
			socket.end();
			return;
		}
		if (msg.type === 'create') {
			if (rooms.size >= maxRooms)
				throw new Error('Server is full');
			const code = createCode();
			rooms.set(code, {code, host: socket, guest: null, public: msg.public === true});
			socket.room = code;
			send(socket, {type: 'created', code});
			return;
		}
		if (msg.type === 'join') {
			if (typeof msg.code !== 'string' || !/^[A-Z2-9]{6}$/.test(msg.code))
				throw new Error('Invalid room code');
			const room = rooms.get(msg.code);
			if (!room || room.guest)
				throw new Error('Room not found or full');
			room.guest = socket;
			socket.room = room.code;
			send(socket, {type: 'joined', code: room.code});
			send(room.host, {type: 'peer_joined'});
			return;
		}
		throw new Error('Create or join a room first');
	}
	const room = rooms.get(socket.room);
	if (!room)
		throw new Error('Room closed');
	const peer = socket === room.host ? room.guest : room.host;
	if (!peer)
		throw new Error('Waiting for another player');
	const hostOnly = ['song', 'start', 'room_stage'];
	const allowed = ['song', 'ready', 'start', 'score', 'hit', 'finish', 'cancel', 'lobby_ready', 'room_character', 'room_stage'];
	if (!allowed.includes(msg.type) || (hostOnly.includes(msg.type) && socket !== room.host))
		throw new Error('Message not allowed');
	if (msg.type === 'room_character' && (typeof msg.character !== 'string' || !/^[a-zA-Z0-9_-]{1,64}$/.test(msg.character)))
		throw new Error('Invalid character');
	if (msg.type === 'room_stage' && (typeof msg.stage !== 'string' || !['stage', 'philly', 'limo'].includes(msg.stage)))
		throw new Error('Invalid stage');
	send(peer, msg);
}

const server = net.createServer(socket => {
	if (connections >= maxConnections) {
		socket.destroy();
		return;
	}
	connections++;
	socket.setEncoding('utf8');
	socket.setNoDelay(true);
	socket.setTimeout(idleTimeout);
	let buffer = '';
	let messages = 0;
	let windowStart = Date.now();
	socket.on('data', data => {
		buffer += data;
		if (buffer.length > maxLine && !buffer.includes('\n')) {
			socket.destroy();
			return;
		}
		let end;
		while ((end = buffer.indexOf('\n')) !== -1) {
			const line = buffer.slice(0, end);
			buffer = buffer.slice(end + 1);
			if (line.length > maxLine) {
				socket.destroy();
				return;
			}
			if (Date.now() - windowStart >= 1000) {
				windowStart = Date.now();
				messages = 0;
			}
			if (++messages > 100) {
				socket.destroy();
				return;
			}
			try {
				handle(socket, JSON.parse(line));
			} catch (error) {
				send(socket, {type: 'error', message: error.message});
				socket.end();
				return;
			}
		}
		if (buffer.length > maxLine)
			socket.destroy();
	});
	socket.on('timeout', () => socket.destroy());
	socket.on('error', () => socket.destroy());
	socket.on('close', () => {
		connections--;
		closeRoom(socket);
	});
});

server.on('error', error => {
	console.error('Relay error:', error.message);
	process.exitCode = 1;
});
server.listen(port, host, () => console.log(`Chud relay listening on ${host}:${server.address().port}`));
