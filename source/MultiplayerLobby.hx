package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.ui.FlxInputText;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import haxe.crypto.Md5;
import haxe.Json;
using StringTools;

class MultiplayerLobby extends MusicBeatState
{
	static inline var DEFAULT_ADDRESS = "sakura.proxy.rlwy.net";
	static inline var DEFAULT_PORT = 33197;
	var address:FlxInputText;
	var port:FlxInputText;
	var room:FlxInputText;
	var status:FlxText;
	var modeButton:FlxButton;
	var selectButton:FlxButton;
	var previousMouseVisible:Bool;
	var publicRoom:Bool = true;
	var publicButton:FlxButton;
	var roomButtons:Array<FlxButton> = [];
	var availableRooms:Array<String> = [];
	var roomPage:Int = 0;
	var initialAction:String;
	var fetchingRooms:Bool = false;

	public function new(action:String = "")
	{
		super();
		initialAction = action;
	}

	override function create():Void
	{
		super.create();
		previousMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		OnlineMenuStyle.background(this);
		OnlineMenuStyle.panel(this, 60, 95, FlxG.width - 120, 145);
		OnlineMenuStyle.panel(this, 60, 250, FlxG.width - 120, 70);
		OnlineMenuStyle.panel(this, 60, 340, FlxG.width - 120, 195);
		var title = new FlxText(40, 30, FlxG.width - 80, "MULTIPLAYER", 36);
		title.setFormat(Paths.font("vcr.ttf"), 36, FlxColor.WHITE, CENTER);
		add(title);
		add(new FlxText(80, 110, 500, "Relay address (LAN IP or public server):", 18));
		var savedAddress:String = FlxG.save.data.multiplayerAddress;
		var savedPort:Dynamic = FlxG.save.data.multiplayerPort;
		address = new FlxInputText(80, 140, 400, savedAddress == null ? DEFAULT_ADDRESS : savedAddress, 20);
		add(address);
		add(new FlxText(500, 110, 150, "Port:", 18));
		port = new FlxInputText(500, 140, 100, savedPort == null ? Std.string(DEFAULT_PORT) : Std.string(savedPort), 20);
		add(port);
		add(new FlxText(620, 110, 250, "Room code:", 18));
		room = new FlxInputText(620, 140, 180, "", 20);
		add(room);
		add(new FlxButton(80, 200, "Create room", function() connect(true)));
		add(new FlxButton(200, 200, "Join room", function() connect(false)));
		modeButton = new FlxButton(320, 200, Multiplayer.mode == "versus" ? "Versus" : "Duet", function()
		{
			Multiplayer.mode = Multiplayer.mode == "versus" ? "duet" : "versus";
			modeButton.label.text = Multiplayer.mode == "versus" ? "Versus" : "Duet";
		});
		add(modeButton);
		selectButton = new FlxButton(440, 200, "Pick song", function()
		{
			if (Multiplayer.active && Multiplayer.host && Multiplayer.peerConnected && Multiplayer.peerInLobby)
				FlxG.switchState(new FreeplayState());
			else
				status.text = "Create a room and wait for another player first.";
		});
		add(selectButton);
		add(new FlxButton(560, 200, "Leave", function()
		{
			Multiplayer.disconnect();
			FlxG.switchState(new OnlineState());
		}));
		publicButton = new FlxButton(680, 200, "Public", function()
		{
			if (Multiplayer.active)
			{
				status.text = "Choose public or private before creating the room.";
				return;
			}
			publicRoom = !publicRoom;
			publicButton.label.text = publicRoom ? "Public" : "Private";
		});
		add(publicButton);
		add(new FlxButton(800, 200, "Find rooms", findRooms));
		add(new FlxButton(920, 200, "Save server", function() { saveServer(); }));
		for (i in 0...8)
		{
			var index = i;
			var button = new FlxButton(80 + (i % 4) * 170, 360 + Std.int(i / 4) * 55, "", function()
			{
				var at = roomPage * roomButtons.length + index;
				if (at < availableRooms.length)
				{
					room.text = availableRooms[at];
					connect(false);
				}
			});
			button.visible = false;
			button.active = false;
			add(button);
			roomButtons.push(button);
		}
		add(new FlxButton(80, 480, "Prev rooms", function() changeRoomPage(-1)));
		add(new FlxButton(200, 480, "Next rooms", function() changeRoomPage(1)));
		add(new FlxButton(320, 480, "Default server", function()
		{
			address.text = DEFAULT_ADDRESS;
			port.text = Std.string(DEFAULT_PORT);
			saveServer();
		}));
		status = new FlxText(80, 260, FlxG.width - 160,
			"Create or join a room. Change the server for LAN play.", 20);
		status.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, LEFT);
		add(status);
		if (Multiplayer.active)
		{
			Multiplayer.send({type: "lobby_ready"});
			status.text = Multiplayer.host ? "Room " + Multiplayer.code + ": select a song." : "Waiting for the host to select a song.";
		}
		else switch (initialAction)
		{
			case "join": status.text = "Enter a room code and select Join room.";
			case "host": status.text = "Choose Public or Private, then select Create room.";
			case "find": findRooms();
			case "server": status.text = "Enter a server address and port, then select Save server.";
		}
	}

	function saveServer():Bool
	{
		var digits = ~/^[0-9]+$/;
		var portText = port.text.trim();
		var number = digits.match(portText) ? Std.parseInt(portText) : null;
		if (address.text.trim().length == 0 || number == null || number < 1 || number > 65535)
		{
			status.text = "Enter a server address and a port from 1 to 65535.";
			return false;
		}
		FlxG.save.data.multiplayerAddress = address.text.trim();
		FlxG.save.data.multiplayerPort = number;
		FlxG.save.flush();
		status.text = "Server settings saved.";
		return true;
	}

	function connect(create:Bool):Void
	{
		if (!saveServer())
			return;
		var number:Int = FlxG.save.data.multiplayerPort;
		var code = room.text.trim().toUpperCase();
		var validCode = ~/^[A-Z2-9]{6}$/;
		if (!create && !validCode.match(code))
		{
			status.text = "Enter the six-character room code.";
			return;
		}
		fetchingRooms = false;
		availableRooms = [];
		updateRoomButtons();
		Multiplayer.connect(address.text.trim(), number, create, code, publicRoom);
		status.text = "Connecting...";
	}

	function findRooms():Void
	{
		if (Multiplayer.active)
		{
			status.text = "Leave your current room before searching.";
			return;
		}
		if (!saveServer())
			return;
		fetchingRooms = true;
		availableRooms = [];
		roomPage = 0;
		updateRoomButtons();
		Multiplayer.findRooms(address.text.trim(), FlxG.save.data.multiplayerPort);
		status.text = "Searching for public rooms...";
	}

	function changeRoomPage(delta:Int):Void
	{
		var next = roomPage + delta;
		if (next >= 0 && next * roomButtons.length < availableRooms.length)
		{
			roomPage = next;
			updateRoomButtons();
		}
	}

	function updateRoomButtons():Void
	{
		for (i in 0...roomButtons.length)
		{
			var index = roomPage * roomButtons.length + i;
			var button = roomButtons[i];
			button.visible = index < availableRooms.length;
			button.active = button.visible;
			if (button.visible)
				button.label.text = availableRooms[index];
		}
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (!address.hasFocus && !port.hasFocus && !room.hasFocus && controls.BACK)
		{
			Multiplayer.disconnect();
			FlxG.switchState(new OnlineState());
			return;
		}
		Multiplayer.update(elapsed);
		var event = Multiplayer.poll();
		while (event != null)
		{
			switch (event.type)
			{
				case "created":
					FlxG.switchState(new MultiplayerRoom());
					return;
				case "joined":
					FlxG.switchState(new MultiplayerRoom());
					return;
				case "peer_joined":
					status.text = "Player joined room " + Multiplayer.code + ". Pick a mode and song.";
				case "lobby_ready":
					status.text = Multiplayer.host ? "Both players are in the lobby. Pick a mode and song." : "Waiting for the host to select a song.";
				case "rooms":
					if (fetchingRooms)
					{
						fetchingRooms = false;
						var rooms:Array<Dynamic> = cast event.rooms;
						var validCode = ~/^[A-Z2-9]{6}$/;
						for (entry in rooms)
							if (entry != null && Std.isOfType(entry.code, String) && validCode.match(entry.code))
								availableRooms.push(entry.code);
						updateRoomButtons();
						status.text = availableRooms.length == 0 ? "No public rooms found." : "Select a room to join. Showing up to 100 rooms.";
					}
				case "song":
					receiveSong(event, status);
					return;
				case "peer_left", "error", "connection_error":
					fetchingRooms = false;
					status.text = event.type == "peer_left" ? "The other player left." : "Connection failed: " + Std.string(event.message);
					Multiplayer.disconnect();
			}
			event = Multiplayer.poll();
		}
	}

	public static function receiveSong(event:Dynamic, status:FlxText):Void
	{
		var validSong = ~/^[a-z0-9-]+$/;
		if (Multiplayer.host || !Std.isOfType(event.song, String) || !Std.isOfType(event.mode, String)
			|| (event.mode != "versus" && event.mode != "duet") || !Std.isOfType(event.difficulty, Int)
			|| event.difficulty < 0 || event.difficulty > 2 || !Std.isOfType(event.week, Int)
			|| event.week < 0 || event.week > 7 || !Std.isOfType(event.hash, String) || !Std.isOfType(event.etterna, Bool)
			|| !validSong.match(event.song))
		{
			status.text = "Host sent an invalid song selection.";
			Multiplayer.disconnect();
			return;
		}
		if (event.etterna != FlxG.save.data.etternaMode)
		{
			status.text = "Both players must use the same Etterna Mode setting.";
			Multiplayer.send({type: "cancel"});
			return;
		}
		var loaded = Song.loadFromJson(Highscore.formatSong(event.song, event.difficulty), event.song);
		if (loaded == null || Md5.encode(Json.stringify(loaded)) != event.hash)
		{
			status.text = "Chart missing or different. Both players need the same song and chart.";
			Multiplayer.send({type: "cancel"});
			return;
		}
		Multiplayer.mode = event.mode;
		Multiplayer.peerInLobby = false;
		Multiplayer.remoteScore = 0;
		Multiplayer.remoteMisses = 0;
		Multiplayer.remoteCombo = 0;
		Multiplayer.remoteAccuracy = 0;
		Multiplayer.remoteFinished = false;
		PlayState.SONG = loaded;
		PlayState.isStoryMode = false;
		PlayState.loadRep = false;
		PlayState.storyDifficulty = event.difficulty;
		PlayState.storyWeek = event.week;
		LoadingState.loadAndSwitchState(new PlayState());
	}

	override function destroy():Void
	{
		FlxG.mouse.visible = previousMouseVisible;
		super.destroy();
	}
}
#end
