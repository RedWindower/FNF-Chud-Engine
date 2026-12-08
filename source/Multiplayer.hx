package;

#if windows
import haxe.Json;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Thread;
using StringTools;

class Multiplayer
{
	public static var active:Bool = false;
	public static var host:Bool = false;
	public static var mode:String = "versus";
	public static var code:String = "";
	public static var peerConnected:Bool = false;
	public static var remoteScore:Int = 0;
	public static var remoteMisses:Int = 0;
	public static var remoteFinished:Bool = false;
	public static var peerInLobby:Bool = false;
	static var socket:Socket;
	static var outgoing:Deque<String>;
	static var incoming:Deque<Dynamic> = new Deque<Dynamic>();
	static var generation:Int = 0;
	static var heartbeat:Float = 0;

	public static function connect(address:String, port:Int, create:Bool, room:String, publicRoom:Bool = false):Void
	{
		disconnect();
		active = true;
		host = create;
		var id = generation;
		var queue = new Deque<String>();
		var resultQueue = incoming;
		outgoing = queue;
		Thread.create(function()
		{
			var connection:Socket = null;
			try
			{
				connection = new Socket();
				connection.setTimeout(10);
				connection.connect(new Host(address), port);
				connection.setTimeout(0);
				connection.setFastSend(true);
				if (id != generation)
				{
					connection.close();
					return;
				}
				socket = connection;
				var outputSocket = connection;
				Thread.create(function()
				{
					try
					{
						while (id == generation)
						{
							var line = queue.pop(true);
							if (line == null || id != generation)
								break;
							outputSocket.output.writeString(line + "\n");
							outputSocket.output.flush();
						}
					}
					catch (e:Dynamic)
					{
						if (id == generation)
							resultQueue.add({type: "connection_error", message: Std.string(e)});
					}
				});
				if (create)
				{
					var createMessage:Dynamic = {type: "create"};
					Reflect.setField(createMessage, "public", publicRoom);
					queue.add(Json.stringify(createMessage));
				}
				else
					queue.add(Json.stringify({type: "join", code: room}));
				while (id == generation)
				{
					var buffer = new StringBuf();
					var length = 0;
					while (true)
					{
						var ch = connection.input.readByte();
						if (ch == 10)
							break;
						if (++length > 8192)
							throw "Relay message is too large.";
						buffer.addChar(ch);
					}
					if (id != generation)
						break;
					var line = buffer.toString();
					var message:Dynamic = Json.parse(line);
					if (message == null || !Std.isOfType(message.type, String))
						throw "Invalid relay message.";
					resultQueue.add(message);
				}
			}
			catch (e:Dynamic)
			{
				if (id == generation)
					resultQueue.add({type: "connection_error", message: Std.string(e)});
			}
			if (connection != null)
				try connection.close() catch (e:Dynamic) trace("Multiplayer socket close: " + e);
		});
	}

	public static function findRooms(address:String, port:Int):Void
	{
		disconnect();
		var id = generation;
		var resultQueue = incoming;
		Thread.create(function()
		{
			var connection:Socket = null;
			try
			{
				connection = new Socket();
				connection.setTimeout(10);
				connection.connect(new Host(address), port);
				connection.output.writeString('{"type":"list"}\n');
				connection.output.flush();
				var buffer = new StringBuf();
				var length = 0;
				while (true)
				{
					var ch = connection.input.readByte();
					if (ch == 10)
						break;
					if (++length > 8192)
						throw "Room list is too large.";
					buffer.addChar(ch);
				}
				var result:Dynamic = Json.parse(buffer.toString());
				if (result == null || result.type != "rooms" || !Std.isOfType(result.rooms, Array))
					throw "Invalid room list.";
				if (id == generation)
					resultQueue.add(result);
			}
			catch (e:Dynamic)
			{
				if (id == generation)
					resultQueue.add({type: "connection_error", message: Std.string(e)});
			}
			if (connection != null)
				try connection.close() catch (e:Dynamic) trace("Room list socket close: " + e);
		});
	}

	public static function send(message:Dynamic):Void
	{
		if (!active || outgoing == null)
			return;
		var data = Json.stringify(message);
		if (data.length > 8192)
			throw "Multiplayer message is too large.";
		outgoing.add(data);
	}

	public static function update(elapsed:Float):Void
	{
		if (!active)
			return;
		heartbeat += elapsed;
		if (heartbeat >= 25)
		{
			heartbeat = 0;
			send({type: "ping"});
		}
	}

	public static function poll():Dynamic
	{
		var event = incoming.pop(false);
		if (event != null)
		{
			switch (event.type)
			{
				case "created": code = event.code;
				case "joined": code = event.code; peerConnected = true; peerInLobby = true;
				case "peer_joined": peerConnected = true; peerInLobby = true;
				case "lobby_ready": peerInLobby = true;
				case "peer_left": peerConnected = false;
			}
		}
		return event;
	}

	public static function disconnect():Void
	{
		generation++;
		active = false;
		peerConnected = false;
		remoteScore = 0;
		remoteMisses = 0;
		remoteFinished = false;
		peerInLobby = false;
		code = "";
		heartbeat = 0;
		if (outgoing != null)
			outgoing.add("");
		outgoing = null;
		if (socket != null)
		{
			try socket.close() catch (e:Dynamic) trace("Multiplayer socket close: " + e);
			socket = null;
		}
		incoming = new Deque<Dynamic>();
	}
}
#end
