package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.ui.FlxButton;
import flixel.util.FlxColor;
import openfl.utils.Assets;

class MultiplayerRoom extends MusicBeatState
{
	var characters:Array<String> = ["bf", "dad", "gf"];
	var stages:Array<String> = ["stage", "philly", "limo"];
	var background:FlxSprite;
	var hostSprite:Character;
	var guestSprite:Character;
	var remoteCharacter:String = "bf";
	var status:FlxText;
	var characterLabel:FlxText;
	var stageLabel:FlxText;
	var modeButton:FlxButton;
	var oldMouseVisible:Bool;
	var danceTimer:Float = 0;

	override function create():Void
	{
		super.create();
		oldMouseVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;
		CharacterDefinition.addAvailableCharacters(characters);
		var validName = ~/^[a-zA-Z0-9_-]{1,64}$/;
		characters = characters.filter(function(name) return validName.match(name));
		if (characters.indexOf(Multiplayer.roomCharacter) < 0)
			Multiplayer.roomCharacter = "bf";
		if (!Multiplayer.host)
			Multiplayer.roomStage = "stage";

		background = new FlxSprite();
		add(background);
		status = new FlxText(20, 54, FlxG.width - 40, "", 18);
		status.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		showStage();
		showCharacters();
		add(new FlxSprite().makeGraphic(FlxG.width, 100, 0xdd101524));
		add(new FlxSprite(0, 540).makeGraphic(FlxG.width, 180, 0xee101524));
		add(new FlxSprite(0, 540).makeGraphic(FlxG.width, 3, 0xff55d8ef));

		var title = new FlxText(20, 15, FlxG.width - 40, "ROOM " + Multiplayer.code, 28);
		title.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(title);
		add(status);
		characterLabel = new FlxText(20, 550, FlxG.width - 40, "", 18);
		characterLabel.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(characterLabel);
		stageLabel = new FlxText(20, 580, FlxG.width - 40, "", 18);
		stageLabel.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(stageLabel);
		add(new FlxButton(70, 630, "Prev char", function() changeCharacter(-1)));
		add(new FlxButton(170, 630, "Next char", function() changeCharacter(1)));
		if (Multiplayer.host)
		{
			add(new FlxButton(290, 630, "Prev stage", function() changeStage(-1)));
			add(new FlxButton(390, 630, "Next stage", function() changeStage(1)));
			modeButton = new FlxButton(510, 630, "", function()
			{
				Multiplayer.mode = Multiplayer.mode == "versus" ? "duet" : "versus";
				refreshLabels();
			});
			add(modeButton);
			add(new FlxButton(610, 630, "Pick song", pickSong));
		}
		add(new FlxButton(750, 630, "Leave", leave));
		refreshLabels();
		if (Multiplayer.peerConnected)
		{
			Multiplayer.send({type: "lobby_ready"});
			sendSelection();
		}
	}

	function showStage():Void
	{
		var image = switch (Multiplayer.roomStage)
		{
			case "philly": Paths.image("philly/sky", "week3");
			case "limo": Paths.image("limo/limoSunset", "week4");
			default: Paths.image("stageback", "shared");
		};
		if (!Assets.exists(image, IMAGE))
		{
			status.text = "Stage background is not available on this client.";
			image = Paths.image("stageback", "shared");
		}
		background.loadGraphic(image);
		background.setGraphicSize(FlxG.width, FlxG.height);
		background.updateHitbox();
	}

	function makeCharacter(name:String, x:Float):Character
	{
		var character = new Character(0, 0, name);
		if (character.height > 330)
		{
			character.setGraphicSize(Std.int(character.width * 330 / character.height));
			character.updateHitbox();
		}
		character.x = x - character.width / 2;
		character.y = 535 - character.height;
		return character;
	}

	function showCharacters():Void
	{
		if (hostSprite != null)
		{
			remove(hostSprite, true);
			hostSprite.destroy();
		}
		if (guestSprite != null)
		{
			remove(guestSprite, true);
			guestSprite.destroy();
			guestSprite = null;
		}
		var hostName = Multiplayer.host ? Multiplayer.roomCharacter : remoteCharacter;
		var guestName = Multiplayer.host ? remoteCharacter : Multiplayer.roomCharacter;
		hostSprite = makeCharacter(characters.indexOf(hostName) >= 0 ? hostName : "bf", 350);
		insert(members.indexOf(background) + 1, hostSprite);
		if (Multiplayer.peerConnected)
		{
			guestSprite = makeCharacter(characters.indexOf(guestName) >= 0 ? guestName : "bf", 900);
			insert(members.indexOf(hostSprite) + 1, guestSprite);
		}
	}

	function refreshLabels():Void
	{
		characterLabel.text = "Your character: " + Multiplayer.roomCharacter
			+ (Multiplayer.peerConnected ? "   |   Other player: " + remoteCharacter : "   |   Waiting for another player");
		stageLabel.text = "Stage: " + Multiplayer.roomStage + (Multiplayer.host ? " (host chooses)" : "");
		if (modeButton != null)
			modeButton.label.text = Multiplayer.mode == "versus" ? "Versus" : "Duet";
	}

	function sendSelection():Void
	{
		if (!Multiplayer.peerConnected)
			return;
		Multiplayer.send({type: "room_character", character: Multiplayer.roomCharacter});
		if (Multiplayer.host)
			Multiplayer.send({type: "room_stage", stage: Multiplayer.roomStage});
	}

	function changeCharacter(delta:Int):Void
	{
		var index = characters.indexOf(Multiplayer.roomCharacter);
		Multiplayer.roomCharacter = characters[(index + delta + characters.length) % characters.length];
		showCharacters();
		refreshLabels();
		if (Multiplayer.peerConnected)
			Multiplayer.send({type: "room_character", character: Multiplayer.roomCharacter});
	}

	function changeStage(delta:Int):Void
	{
		var index = stages.indexOf(Multiplayer.roomStage);
		Multiplayer.roomStage = stages[(index + delta + stages.length) % stages.length];
		showStage();
		refreshLabels();
		if (Multiplayer.peerConnected)
			Multiplayer.send({type: "room_stage", stage: Multiplayer.roomStage});
	}

	function pickSong():Void
	{
		if (Multiplayer.peerConnected && Multiplayer.peerInLobby)
			FlxG.switchState(new FreeplayState());
		else
			status.text = "Wait for the other player to enter the room.";
	}

	function leave():Void
	{
		Multiplayer.disconnect();
		FlxG.switchState(new OnlineState());
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (controls.BACK)
		{
			leave();
			return;
		}
		danceTimer += elapsed;
		if (danceTimer >= 0.6)
		{
			danceTimer = 0;
			if (hostSprite != null) hostSprite.dance();
			if (guestSprite != null) guestSprite.dance();
		}
		Multiplayer.update(elapsed);
		var event = Multiplayer.poll();
		while (event != null)
		{
			switch (event.type)
			{
				case "peer_joined", "lobby_ready":
					showCharacters();
					refreshLabels();
					sendSelection();
				case "room_character":
					var validName = ~/^[a-zA-Z0-9_-]{1,64}$/;
					if (!Std.isOfType(event.character, String) || !validName.match(event.character))
						status.text = "The other player sent an invalid character.";
					else
					{
						remoteCharacter = event.character;
						status.text = characters.indexOf(remoteCharacter) >= 0 ? "" : "The other player's character is not installed; showing BF.";
						showCharacters();
						refreshLabels();
					}
				case "room_stage":
					if (Multiplayer.host || !Std.isOfType(event.stage, String) || stages.indexOf(event.stage) < 0)
						status.text = "The other player sent an invalid stage.";
					else
					{
						Multiplayer.roomStage = event.stage;
						showStage();
						refreshLabels();
					}
				case "song":
					MultiplayerLobby.receiveSong(event, status);
					return;
				case "peer_left", "error", "connection_error":
					Song.pendingWarning = event.type == "peer_left" ? "The other player left." : "Connection failed: " + Std.string(event.message);
					Multiplayer.disconnect();
					FlxG.switchState(new OnlineState());
					return;
			}
			event = Multiplayer.poll();
		}
	}

	override function destroy():Void
	{
		FlxG.mouse.visible = oldMouseVisible;
		super.destroy();
	}
}
#end
