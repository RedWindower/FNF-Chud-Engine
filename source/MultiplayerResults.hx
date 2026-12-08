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
	var display:FlxText;
	var wait:Float = 0;
	var disconnected:Bool = false;
	var opponentScore:Int = 0;
	var opponentMisses:Int = 0;
	var opponentFinished:Bool = false;

	public function new(score:Int, misses:Int)
	{
		super();
		this.score = score;
		this.misses = misses;
	}

	override function create():Void
	{
		super.create();
		add(new FlxSprite().loadGraphic(Paths.image("menuBGBlue")));
		display = new FlxText(40, 100, FlxG.width - 80, "", 28);
		display.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
		add(display);
		opponentScore = Multiplayer.remoteScore;
		opponentMisses = Multiplayer.remoteMisses;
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
					if (Std.isOfType(event.score, Int) && Std.isOfType(event.misses, Int)
						&& event.misses >= 0 && event.misses <= 1000000)
					{
						Multiplayer.remoteScore = event.score;
						Multiplayer.remoteMisses = event.misses;
						opponentScore = event.score;
						opponentMisses = event.misses;
						if (event.type == "finish")
						{
							Multiplayer.remoteFinished = true;
							opponentFinished = true;
						}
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
			+ "\nOpponent score: " + opponentScore + " | Misses: " + opponentMisses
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
				FlxG.switchState(new MultiplayerLobby());
			else
				FlxG.switchState(new MainMenuState());
		}
	}
}
#end
