'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {spawn} = require('node:child_process');
const net = require('node:net');
const path = require('node:path');
const readline = require('node:readline');
const {once} = require('node:events');

function client(port) {
	const socket = net.createConnection(port, '127.0.0.1');
	const lines = readline.createInterface({input: socket});
	const queue = [];
	let waiting;
	lines.on('line', line => {
		const message = JSON.parse(line);
		if (waiting) {
			const resolve = waiting;
			waiting = null;
			resolve(message);
		} else {
			queue.push(message);
		}
	});
	socket.on('error', () => {});
	return {
		socket,
		send: message => socket.write(JSON.stringify(message) + '\n'),
		next: () => {
			if (queue.length)
				return Promise.resolve(queue.shift());
			return new Promise((resolve, reject) => {
				const timeout = setTimeout(() => {
					waiting = null;
					reject(new Error('Timed out waiting for relay response'));
				}, 3000);
				waiting = message => {
					clearTimeout(timeout);
					resolve(message);
				};
			});
		}
	};
}

test('rooms relay messages, reject full rooms and host-only spoofing', {timeout: 10000}, async () => {
	const relay = spawn(process.execPath, [path.join(__dirname, 'relay.js')], {
		env: {...process.env, HOST: '127.0.0.1', PORT: '0'},
		stdio: ['ignore', 'pipe', 'pipe']
	});
	let host;
	let guest;
	let extra;
	let finder;
	try {
		const output = readline.createInterface({input: relay.stdout});
		const [line] = await once(output, 'line');
		const port = Number(line.match(/:(\d+)$/)[1]);
		host = client(port);
		guest = client(port);
		extra = client(port);
		finder = client(port);
		host.send({type: 'create', public: true});
		const created = await host.next();
		assert.match(created.code, /^[A-Z2-9]{6}$/);
		finder.send({type: 'list'});
		const rooms = await finder.next();
		assert.deepEqual(rooms.rooms, [{code: created.code}]);
		guest.send({type: 'join', code: created.code});
		assert.equal((await guest.next()).type, 'joined');
		assert.equal((await host.next()).type, 'peer_joined');
		extra.send({type: 'join', code: created.code});
		assert.equal((await extra.next()).type, 'error');
		host.send({type: 'room_stage', stage: 'philly'});
		assert.deepEqual(await guest.next(), {type: 'room_stage', stage: 'philly'});
		guest.send({type: 'room_character', character: 'dad'});
		assert.deepEqual(await host.next(), {type: 'room_character', character: 'dad'});
		host.send({type: 'song', song: 'tutorial'});
		assert.equal((await guest.next()).song, 'tutorial');
		guest.send({type: 'ready'});
		assert.equal((await host.next()).type, 'ready');
		const stats = {type: 'score', score: 700, misses: 2, combo: 4, accuracy: 95.5};
		guest.send(stats);
		assert.deepEqual(await host.next(), stats);
		guest.send({type: 'start'});
		assert.equal((await guest.next()).type, 'error');
		assert.equal((await host.next()).type, 'peer_left');
	} finally {
		for (const peer of [host, guest, extra, finder])
			if (peer) peer.socket.destroy();
		relay.kill();
	}
});

test('private and full rooms are not listed', {timeout: 10000}, async () => {
	const relay = spawn(process.execPath, [path.join(__dirname, 'relay.js')], {
		env: {...process.env, HOST: '127.0.0.1', PORT: '0'},
		stdio: ['ignore', 'pipe', 'pipe']
	});
	const peers = [];
	try {
		const output = readline.createInterface({input: relay.stdout});
		const [line] = await once(output, 'line');
		const port = Number(line.match(/:(\d+)$/)[1]);
		const host = client(port);
		const guest = client(port);
		const privateHost = client(port);
		const finder = client(port);
		peers.push(host, guest, privateHost, finder);
		host.send({type: 'create', public: true});
		const room = await host.next();
		guest.send({type: 'join', code: room.code});
		await guest.next();
		await host.next();
		privateHost.send({type: 'create', public: false});
		await privateHost.next();
		finder.send({type: 'list'});
		assert.deepEqual((await finder.next()).rooms, []);
	} finally {
		for (const peer of peers) peer.socket.destroy();
		relay.kill();
	}
});
