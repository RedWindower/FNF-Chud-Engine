package;

import flash.text.TextField;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;


#if desktop
import Discord.DiscordClient;
#end

using StringTools;

class FreeplayState extends MusicBeatState
{
	var songs:Array<SongMetadata> = [];

	var selector:FlxText;
	var curSelected:Int = 0;
	var curDifficulty:Int = 1;

	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var intendedScore:Int = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	private var curPlaying:Bool = false;

	private var iconArray:Array<HealthIcon> = [];
	private var discoveryWarning:String;

	override function create()
	{
		var initSonglist = CoolUtil.coolTextFile(Paths.txt('freeplaySonglist'));

		for (i in 0...initSonglist.length)
		{
			addSong(initSonglist[i], 1, 'gf');
		}

		/* 
			if (FlxG.sound.music != null)
			{
				if (!FlxG.sound.music.playing)
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
			}
		 */

		 #if desktop
		 // Updating Discord Rich Presence
		 DiscordClient.changePresence("In the Menus", null);
		 #end

		var isDebug:Bool = false;

		#if debug
		isDebug = true;
		#end

			addWeek(['Bopeebo', 'Fresh', 'Dadbattle'], 1, ['dad']);
			addWeek(['Spookeez', 'South', 'Monster'], 2, ['spooky', 'spooky', 'monster']);
			addWeek(['Pico', 'Philly', 'Blammed'], 3, ['pico']);

			addWeek(['Satin-Panties', 'High', 'Milf'], 4, ['mom']);
			addWeek(['Cocoa', 'Eggnog', 'Winter-Horrorland'], 5, ['parents-christmas', 'parents-christmas', 'monster-christmas']);
			
			addWeek(['Senpai', 'Roses', 'Thorns'], 6, ['senpai', 'senpai', 'spirit']);
			addWeek(['Circle-Vaule'], 7, ['samel']);

		discoverSongs();
		#if windows
		for (song in ModAssets.songs)
			addSong(song, 0, "bf");
		#end

		// LOAD MUSIC

		// LOAD CHARACTERS

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuBGBlue'));
		add(bg);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(0, (70 * i) + 30, songs[i].songName, true, false);
			songText.isMenuItem = true;
			songText.targetY = i;
			grpSongs.add(songText);

			var icon:HealthIcon = new HealthIcon(songs[i].songCharacter);
			icon.sprTracker = songText;

			// using a FlxGroup is too much fuss!
			iconArray.push(icon);
			add(icon);

			// songText.x += 40;
			// DONT PUT X IN THE FIRST PARAMETER OF new ALPHABET() !!
			// songText.screenCenter(X);
		}

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		// scoreText.autoSize = false;
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);
		// scoreText.alignment = RIGHT;

		var scoreBG:FlxSprite = new FlxSprite(scoreText.x - 6, 0).makeGraphic(Std.int(FlxG.width * 0.35), 66, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);

		changeSelection();
		changeDiff();

		// FlxG.sound.playMusic(Paths.music('title'), 0);
		// FlxG.sound.music.fadeIn(2, 0, 0.8);
		selector = new FlxText();

		selector.size = 40;
		selector.text = ">";
		// add(selector);

		var swag:Alphabet = new Alphabet(1, 0, "swag");

		// JUST DOIN THIS SHIT FOR TESTING!!!
		/* 
			var md:String = Markdown.markdownToHtml(Assets.getText('CHANGELOG.md'));

			var texFel:TextField = new TextField();
			texFel.width = FlxG.width;
			texFel.height = FlxG.height;
			// texFel.
			texFel.htmlText = md;

			FlxG.stage.addChild(texFel);

			// scoreText.textField.htmlText = md;

			trace(md);
		 */

		super.create();
		if (discoveryWarning != null)
			Song.warn(discoveryWarning);
		#if windows
		if (ModAssets.directory != null)
			Song.warn("Basic mod enabled: Lua, events, shaders, videos and custom UI are disabled.");
		#end
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String)
	{
		for (song in songs)
			if (song.songName.toLowerCase() == songName.toLowerCase())
				return;
		songs.push(new SongMetadata(songName, weekNum, songCharacter));
	}

	function discoverSongs():Void
	{
		try
		{
			var candidates:Array<String> = [];
			var assetIds = OpenFlAssets.list(TEXT);
			if (assetIds == null || assetIds.length == 0)
				throw 'No registered text assets could be enumerated.';
			for (id in assetIds)
			{
				var parts = id.split('/');
				if (parts.length != 4 || parts[0] != 'assets' || parts[1] != 'data')
					continue;
				var name = parts[2];
				if (parts[3] != name + '.json' || name == 'offsettest')
					continue;
				if (!~/^[a-z0-9][a-z0-9-]*$/.match(name))
				{
					var message = 'Freeplay cannot discover "' + id + '": use lowercase letters, digits and hyphens.';
					FlxG.log.warn(message);
					if (discoveryWarning == null)
						discoveryWarning = message;
					continue;
				}
				candidates.push(name);
			}
			candidates.sort(Reflect.compare);
			for (name in candidates)
			{
				var exists = false;
				for (song in songs)
					if (song.songName.toLowerCase() == name)
						exists = true;
				if (!exists)
					songs.push(new SongMetadata(name, 0, 'bf', true));
			}
		}
		catch (e:Dynamic)
		{
			discoveryWarning = 'Freeplay song discovery failed: ' + Std.string(e);
		}
	}

	public function addWeek(songs:Array<String>, weekNum:Int, ?songCharacters:Array<String>)
	{
		if (songCharacters == null)
			songCharacters = ['bf'];

		var num:Int = 0;
		for (song in songs)
		{
			addSong(song, weekNum, songCharacters[num]);

			if (songCharacters.length != 1)
				num++;
		}
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		#if windows
		if (Multiplayer.active)
		{
			Multiplayer.update(elapsed);
			var event = Multiplayer.poll();
			while (event != null)
			{
				if (event.type == "peer_left" || event.type == "connection_error" || event.type == "error" || event.type == "cancel")
				{
					Multiplayer.disconnect();
					Song.pendingWarning = "Multiplayer connection ended: " + Std.string(event.message);
					FlxG.switchState(new MainMenuState());
					return;
				}
				event = Multiplayer.poll();
			}
		}
		#end

		if (FlxG.sound.music.volume < 0.7)
		{
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;
		}

		lerpScore = Math.floor(FlxMath.lerp(lerpScore, intendedScore, 0.4));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;

		scoreText.text = "PERSONAL BEST:" + lerpScore;

		var upP = controls.UP_P;
		var downP = controls.DOWN_P;
		var accepted = controls.ACCEPT;

		if (upP)
		{
			changeSelection(-1);
		}
		if (downP)
		{
			changeSelection(1);
		}

		if (controls.LEFT_P)
			changeDiff(-1);
		if (controls.RIGHT_P)
			changeDiff(1);

		if (controls.BACK)
		{
			#if windows
			if (LocalCoop.active)
			{
				LocalCoop.active = false;
				FlxG.switchState(new LocalCoopSetup());
				return;
			}
			if (Multiplayer.active)
			{
				FlxG.switchState(new MultiplayerRoom());
				return;
			}
			#end
			FlxG.switchState(new MainMenuState());
		}

		if (accepted)
		{
			var poop:String = Highscore.formatSong(songs[curSelected].songName.toLowerCase(), curDifficulty);

			trace(poop);

			var loaded = Song.loadFromJson(poop, songs[curSelected].songName.toLowerCase());
			if (loaded == null)
				return;
			if (songs[curSelected].discovered)
			{
				if (loaded.song.toLowerCase() != songs[curSelected].songName)
				{
					Song.warn('Chart song name must match its folder: ' + songs[curSelected].songName);
					return;
				}
				try
				{
					if (OpenFlAssets.getLibrary("songs") == null)
					{
						#if PRELOAD_ALL
						Song.warn('Cannot verify custom song audio: the songs library is not loaded on this target.');
						return;
						#end
					}
					else
					{
						var inst = Paths.inst(loaded.song);
						var voices = Paths.voices(loaded.song);
						if (!OpenFlAssets.exists(inst, SOUND))
						{
							Song.warn('Missing instrumental asset: ' + inst);
							return;
						}
						if (loaded.needsVoices && !OpenFlAssets.exists(voices, SOUND))
						{
							Song.warn('Missing voices asset: ' + voices);
							return;
						}
					}
				}
				catch (e:Dynamic)
				{
					Song.warn('Cannot verify custom song audio: ' + Std.string(e));
					return;
				}
			}
			PlayState.SONG = loaded;
			PlayState.isStoryMode = false;
			PlayState.storyDifficulty = curDifficulty;
			PlayState.storyWeek = songs[curSelected].week;
			#if windows
			if (Multiplayer.active)
			{
				var folder = songs[curSelected].songName.toLowerCase();
				var validSong = ~/^[a-z0-9-]+$/;
				if (!Multiplayer.host || !Multiplayer.peerConnected || !validSong.match(folder))
				{
					Song.warn("Cannot start this multiplayer song.");
					return;
				}
				PlayState.loadRep = false;
				Multiplayer.peerInLobby = false;
				Multiplayer.remoteScore = 0;
				Multiplayer.remoteMisses = 0;
				Multiplayer.remoteCombo = 0;
				Multiplayer.remoteAccuracy = 0;
				Multiplayer.remoteFinished = false;
				Multiplayer.send({type: "song", song: folder, difficulty: curDifficulty, week: PlayState.storyWeek,
					mode: Multiplayer.mode, etterna: FlxG.save.data.etternaMode,
					hash: haxe.crypto.Md5.encode(haxe.Json.stringify(loaded))});
			}
			#end
			trace('CUR WEEK' + PlayState.storyWeek);
			LoadingState.loadAndSwitchState(new PlayState());
		}
	}

	function changeDiff(change:Int = 0)
	{
		curDifficulty += change;

		if (curDifficulty < 0)
			curDifficulty = 2;
		if (curDifficulty > 2)
			curDifficulty = 0;

		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
		#end

		switch (curDifficulty)
		{
			case 0:
				diffText.text = "EASY";
			case 1:
				diffText.text = 'NORMAL';
			case 2:
				diffText.text = "HARD";
		}
	}

	function changeSelection(change:Int = 0)
	{
		#if !switch
		// NGio.logEvent('Fresh');
		#end

		// NGio.logEvent('Fresh');
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		curSelected += change;

		if (curSelected < 0)
			curSelected = songs.length - 1;
		if (curSelected >= songs.length)
			curSelected = 0;

		// selector.y = (70 * curSelected) + 30;

		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
		// lerpScore = 0;
		#end

		#if PRELOAD_ALL
		if (!songs[curSelected].discovered)
		{
			var preview = Song.loadFromJson(Highscore.formatSong(songs[curSelected].songName,0),songs[curSelected].songName.toLowerCase());
			if (preview != null)
			{
				Conductor.changeBPM(preview.bpm);
				#if windows
				if (ModAssets.songs.indexOf(songs[curSelected].songName.toLowerCase()) >= 0)
					FlxG.sound.playMusic(ModAssets.audio(songs[curSelected].songName, false), 0);
				else
				#end
					FlxG.sound.playMusic(Paths.inst(songs[curSelected].songName), 0);
			}
		}
		#end

		var bullShit:Int = 0;

		for (i in 0...iconArray.length)
		{
			iconArray[i].alpha = 0.6;
		}

		iconArray[curSelected].alpha = 1;

		for (item in grpSongs.members)
		{
			item.targetY = bullShit - curSelected;
			bullShit++;

			item.alpha = 0.6;
			// item.setGraphicSize(Std.int(item.width * 0.8));

			if (item.targetY == 0)
			{
				item.alpha = 1;
				// item.setGraphicSize(Std.int(item.width));
			}
		}
	}
}

class SongMetadata
{
	public var songName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var discovered:Bool = false;

	public function new(song:String, week:Int, songCharacter:String, discovered:Bool = false)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.discovered = discovered;
	}
}
