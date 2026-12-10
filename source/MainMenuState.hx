package;

import Controls.KeyboardScheme;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.effects.FlxFlicker;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import io.newgrounds.NG;
import lime.app.Application;

#if desktop
import Discord.DiscordClient;
#end

using StringTools;

class MainMenuState extends MusicBeatState
{
	var curSelected:Int = 0;

	var menuItems:FlxTypedGroup<FlxSprite>;

	#if !switch
	var optionShit:Array<String> = ['story mode', 'freeplay', 'donate', 'options'];
	#else
	var optionShit:Array<String> = ['story mode', 'freeplay'];
	#end

	var newGaming:FlxText;
	var newGaming2:FlxText;
	var newInput:Bool = true;

	public static var nightly:String = "-Nightly.3";

	public static var kadeEngineVer:String = "1.3.1" + nightly;
	public static var gameVer:String = "0.2.7.1";
	public static var chudEngineVer(get, never):String;

	static function get_chudEngineVer():String
	{
		return Std.string(Application.current.meta.get("version"));
	}

	var magenta:FlxSprite;
	var camFollow:FlxObject;
	var animateEntrance:Bool;
	var entering:Bool = false;
	var entranceTweens:Array<FlxTween> = [];

	public function new(animateEntrance:Bool = false)
	{
		super();
		this.animateEntrance = animateEntrance;
	}

	override function create()
	{
		#if windows
		LocalCoop.active = false;
		if (ModAssets.directory == null && FlxG.save.data.activeModDirectory != null)
		{
			try
			{
				ModAssets.activate(FlxG.save.data.activeModDirectory);
			}
			catch (e:Dynamic)
			{
				Song.pendingWarning = "Could not activate installed mod: " + Std.string(e);
				FlxG.save.data.activeModDirectory = null;
				FlxG.save.flush();
			}
		}
		#end
		#if (windows && !debug)
		EngineUpdater.check(chudEngineVer);
		#end
		#if desktop
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		if (!FlxG.sound.music.playing)
		{
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
		}

		persistentUpdate = persistentDraw = true;

		var bg:FlxSprite = new FlxSprite(-80).loadGraphic(Paths.image('menuBG'));
		bg.scrollFactor.x = 0;
		bg.scrollFactor.y = 0.18;
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.screenCenter();
		bg.antialiasing = true;
		add(bg);

		camFollow = new FlxObject(0, 0, 1, 1);
		add(camFollow);

		magenta = new FlxSprite(-80).loadGraphic(Paths.image('menuDesat'));
		magenta.scrollFactor.x = 0;
		magenta.scrollFactor.y = 0.18;
		magenta.setGraphicSize(Std.int(magenta.width * 1.1));
		magenta.updateHitbox();
		magenta.screenCenter();
		magenta.visible = false;
		magenta.antialiasing = true;
		magenta.color = 0xFFfd719b;
		add(magenta);
		// magenta.scrollFactor.set();

		menuItems = new FlxTypedGroup<FlxSprite>();
		add(menuItems);

		var tex = Paths.getSparrowAtlas('FNF_main_menu_assets');

		for (i in 0...optionShit.length)
		{
			var menuItem:FlxSprite = new FlxSprite(0, 60 + (i * 160));
			menuItem.frames = tex;
			menuItem.animation.addByPrefix('idle', optionShit[i] + " basic", 24);
			menuItem.animation.addByPrefix('selected', optionShit[i] + " white", 24);
			menuItem.animation.play('idle');
			menuItem.ID = i;
			menuItem.screenCenter(X);
			menuItems.add(menuItem);
			menuItem.scrollFactor.set();
			menuItem.antialiasing = true;
		}

		FlxG.camera.follow(camFollow, null, 0.60 * (60 / FlxG.save.data.fpsCap));

		var versionShit:FlxText = new FlxText(5, FlxG.height - 18, 0, gameVer + " FNF - " + kadeEngineVer + " Kade Engine - " + chudEngineVer + " Chud Engine", 12);
		versionShit.scrollFactor.set();
		versionShit.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(versionShit);
		#if windows
		var multiplayerHint = new FlxText(5, FlxG.height - 42, 0, "M: Multiplayer | B: Mod browser", 16);
		multiplayerHint.setFormat("VCR OSD Mono", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		multiplayerHint.scrollFactor.set();
		add(multiplayerHint);
		#end

		// NG.core.calls.event.logEvent('swag').send();


		if (FlxG.save.data.dfjk)
			controls.setKeyboardScheme(KeyboardScheme.Solo, true);
		else
			controls.setKeyboardScheme(KeyboardScheme.Duo(true), true);
		controls.applySavedGameplayKeys();

		changeItem();

		super.create();
		Song.showPendingWarning();
		if (animateEntrance)
			startEntrance(bg, versionShit);
	}

	function startEntrance(bg:FlxSprite, versionText:FlxText):Void
	{
		entering = true;
		var backgroundX = bg.x;
		bg.x = FlxG.width;
		entranceTweens.push(FlxTween.tween(bg, {x: backgroundX}, 0.65, {ease: FlxEase.cubeOut}));
		versionText.alpha = 0;
		entranceTweens.push(FlxTween.tween(versionText, {alpha: 1}, 0.4, {startDelay: 0.35}));
		for (item in menuItems.members)
		{
			var targetY = item.y;
			item.y = FlxG.height + 80 + item.ID * 60;
			item.alpha = 0;
			entranceTweens.push(FlxTween.tween(item, {y: targetY, alpha: 1}, 0.6, {
				ease: FlxEase.cubeOut,
				startDelay: 0.15 + item.ID * 0.1,
				onComplete: function(_)
				{
					if (item.ID == menuItems.length - 1)
						entering = false;
				}
			}));
		}
	}

	var selectedSomethin:Bool = false;

	override function update(elapsed:Float)
	{
		#if (windows && !debug)
		var updateCheck = EngineUpdater.poll();
		if (updateCheck != null)
		{
			if (updateCheck.error != null)
				Song.warn("Update check failed: " + updateCheck.error);
			else
			{
				try
				{
					if (EngineUpdater.isNewer(updateCheck.version, EngineUpdater.currentVersion) && !OutdatedSubState.leftState)
					{
						OutdatedSubState.needVer = updateCheck.version;
						FlxG.switchState(new OutdatedSubState());
						return;
					}
				}
				catch (e:Dynamic)
					Song.warn("Update check failed: " + Std.string(e));
			}
		}
		#end
		if (FlxG.sound.music.volume < 0.8)
		{
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;
		}

		if (!selectedSomethin && !entering)
		{
			#if windows
			if (FlxG.keys.justPressed.M)
			{
				FlxG.switchState(new OnlineState());
				return;
			}
			if (FlxG.keys.justPressed.B)
			{
				FlxG.switchState(new ModBrowserState());
				return;
			}
			#end
			if (controls.UP_P)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeItem(-1);
			}

			if (controls.DOWN_P)
			{
				FlxG.sound.play(Paths.sound('scrollMenu'));
				changeItem(1);
			}

			if (controls.BACK)
			{
				FlxG.switchState(new TitleState());
			}

			if (controls.ACCEPT)
			{
				if (optionShit[curSelected] == 'donate')
				{
					#if linux
					Sys.command('/usr/bin/xdg-open', ["https://ninja-muffin24.itch.io/funkin", "&"]);
					#else
					FlxG.openURL('https://ninja-muffin24.itch.io/funkin');
					#end
				}
				else
				{
					selectedSomethin = true;
					FlxG.sound.play(Paths.sound('confirmMenu'));

					FlxFlicker.flicker(magenta, 1.1, 0.15, false);

					menuItems.forEach(function(spr:FlxSprite)
					{
						if (curSelected != spr.ID)
						{
							FlxTween.tween(spr, {alpha: 0}, 1.3, {
								ease: FlxEase.quadOut,
								onComplete: function(twn:FlxTween)
								{
									spr.kill();
								}
							});
						}
						else
						{
							FlxFlicker.flicker(spr, 1, 0.06, false, false, function(flick:FlxFlicker)
							{
								var daChoice:String = optionShit[curSelected];

								switch (daChoice)
								{
									case 'story mode':
										FlxG.switchState(new StoryMenuState());
										trace("Story Menu Selected");
									case 'freeplay':
										FlxG.switchState(new FreeplayState());

										trace("Freeplay Menu Selected");

									case 'options':
										FlxG.switchState(new OptionsMenu());
								}
							});
						}
					});
				}
			}
		}

		super.update(elapsed);

		menuItems.forEach(function(spr:FlxSprite)
		{
			spr.screenCenter(X);
		});
	}

	function changeItem(huh:Int = 0)
	{
		curSelected += huh;

		if (curSelected >= menuItems.length)
			curSelected = 0;
		if (curSelected < 0)
			curSelected = menuItems.length - 1;

		menuItems.forEach(function(spr:FlxSprite)
		{
			spr.animation.play('idle');

			if (spr.ID == curSelected)
			{
				spr.animation.play('selected');
				camFollow.setPosition(spr.getGraphicMidpoint().x, spr.getGraphicMidpoint().y);
			}

			spr.updateHitbox();
		});
	}

	override function destroy():Void
	{
		for (tween in entranceTweens)
			tween.cancel();
		entranceTweens = [];
		super.destroy();
	}
}
