package;

#if windows
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;

class MultiplayerResults extends MusicBeatState
{
	var score:Int;
	var misses:Int;
	var combo:Int;
	var accuracy:Float;
	var display:FlxText;
	var wait:Float = 0;
	var disconnected:Bool = false;
	var opponentScore:Int = 0;
	var opponentMisses:Int = 0;
	var opponentCombo:Int = 0;
	var opponentAccuracy:Float = 0;
	var opponentFinished:Bool = false;

	public function new(score:Int, misses:Int, combo:Int, accuracy:Float)
	{
		super();
		this.score = score;
		this.misses = misses;
		this.combo = combo;
		this.accuracy = accuracy;
	}

	override function create():Void
	{
		super.create();
		OnlineMenuStyle.background(this);
		OnlineMenuStyle.panel(this, 60, 70, FlxG.width - 120, 530);
		display = new FlxText(40, 100, FlxG.width - 80, "", 28);
		display.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
		add(display);
		opponentScore = Multiplayer.remoteScore;
		opponentMisses = Multiplayer.remoteMisses;
		opponentCombo = Multiplayer.remoteCombo;
		opponentAccuracy = Multiplayer.remoteAccuracy;
		opponentFinished = Multiplayer.remoteFinished;
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		Multiplayer.update(elapsed);
		var event = Multiplayer.poll();
		while (event != null)
		{
			switch (event.type)
			{
				case "score", "finish":
					try
					{
						Multiplayer.receiveStats(event);
						opponentScore = event.score;
						opponentMisses = event.misses;
						opponentCombo = Multiplayer.remoteCombo;
						opponentAccuracy = Multiplayer.remoteAccuracy;
						if (event.type == "finish")
						{
							Multiplayer.remoteFinished = true;
							opponentFinished = true;
						}
					}
					catch (e:Dynamic)
					{
						Song.warn(Std.string(e));
						disconnected = true;
						Multiplayer.disconnect();
					}
				case "peer_left", "error", "connection_error", "cancel":
					disconnected = true;
					Multiplayer.disconnect();
			}
			event = Multiplayer.poll();
		}
		wait += elapsed;
		display.text = "RESULTS - " + Multiplayer.mode.toUpperCase()
			+ "\n\nYour score: " + score + " | Misses: " + misses
			+ "\nCombo: " + combo + " | Accuracy: " + Math.round(accuracy * 100) / 100 + "%"
			+ "\nOpponent score: " + opponentScore + " | Misses: " + opponentMisses
			+ "\nCombo: " + opponentCombo + " | Accuracy: " + Math.round(opponentAccuracy * 100) / 100 + "%"
			+ (disconnected ? "\n\nOpponent disconnected." : opponentFinished
				? (Multiplayer.mode == "versus" ? (score == opponentScore ? "\n\nDraw!" : score > opponentScore ? "\n\nYou win!" : "\n\nOpponent wins!") : "\n\nBoth players finished.")
				: "\n\nWaiting for opponent to finish...")
			+ "\n\nENTER: Return to lobby   ESC: Leave";
		if (controls.BACK)
		{
			Multiplayer.disconnect();
			FlxG.sound.playMusic(Paths.music("freakyMenu"));
			FlxG.switchState(new MainMenuState());
		}
		else if (controls.ACCEPT && (opponentFinished || !Multiplayer.active || wait > 60))
		{
			FlxG.sound.playMusic(Paths.music("freakyMenu"));
			if (Multiplayer.active)
				FlxG.switchState(new MultiplayerRoom());
			else
				FlxG.switchState(new MainMenuState());
		}
	}
}
#end
