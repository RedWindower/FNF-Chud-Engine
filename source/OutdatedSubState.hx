package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import lime.app.Application;

class OutdatedSubState extends MusicBeatState
{
	public static var leftState:Bool = false;

	public static var needVer:String = "IDFK LOL";

	#if (windows && !debug)
	var status:FlxText;
	var updating:Bool = false;
	#end

	override function create()
	{
		super.create();
		var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		add(bg);
		#if (windows && !debug)
		var txt:FlxText = new FlxText(0, 0, FlxG.width,
			"Chud Engine update available!\n"
			+ EngineUpdater.currentVersion + " -> " + needVer
			+ "\n\nENTER: Download and install\nG: Open releases page\nESCAPE: Continue without updating",
			32);
		#else
		var txt:FlxText = new FlxText(0, 0, FlxG.width,
			"Kade Engine is Outdated!\n"
			+ MainMenuState.kadeEngineVer
			+ " is your current version\nwhile the most recent version is " + needVer
			+ "!\nPress Space to go to the github or ESCAPE to ignore this!!",
			32);
		#end
		txt.setFormat("VCR OSD Mono", 32, FlxColor.WHITE, CENTER);
		txt.screenCenter();
		add(txt);
		#if (windows && !debug)
		status = new FlxText(30, FlxG.height - 110, FlxG.width - 60, "", 18);
		status.setFormat("VCR OSD Mono", 18, FlxColor.WHITE, CENTER);
		add(status);
		#end
	}

	override function update(elapsed:Float)
	{
		#if (windows && !debug)
		if (!updating && controls.ACCEPT)
		{
			updating = true;
			status.text = "Downloading update...";
			EngineUpdater.download(
				function(progress:Float)
				{
					status.text = "Downloading update... " + Math.floor(progress * 100) + "%";
				},
				function(script:String)
				{
					try
					{
						status.text = "Closing the game to install the update...";
						EngineUpdater.install(script);
					}
					catch (e:Dynamic)
					{
						updating = false;
						status.text = "Could not start installer: " + Std.string(e);
					}
				},
				function(error:String)
				{
					updating = false;
					status.text = error;
				});
		}
		if (!updating && FlxG.keys.justPressed.G)
			FlxG.openURL(EngineUpdater.RELEASES);
		if (!updating && controls.BACK)
		{
			leftState = true;
			FlxG.switchState(new MainMenuState());
		}
		#else
		if (controls.ACCEPT)
		{
			FlxG.openURL("https://github.com/KadeDev/Kade-Engine/releases/latest");
		}
		if (controls.BACK)
		{
			leftState = true;
			FlxG.switchState(new MainMenuState());
		}
		#end
		super.update(elapsed);
	}
}
