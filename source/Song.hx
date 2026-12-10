package;

import Section.SwagSection;
import haxe.Json;
import haxe.format.JsonParser;
import lime.utils.Assets;
import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxTimer;

using StringTools;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var bpm:Int;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var validScore:Bool;
	@:optional var stage:String;
}

class Song
{
	public static var lastError:String = "";
	public static var pendingWarning:String;

	public var song:String;
	public var notes:Array<SwagSection>;
	public var bpm:Int;
	public var needsVoices:Bool = true;
	public var speed:Float = 1;

	public var player1:String = 'bf';
	public var player2:String = 'dad';

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):Null<SwagSong>
	{
		if (folder == null)
			folder = jsonInput;
		var rawJson:String;
		try
		{
			#if windows
			var modChart = ModAssets.text("data/" + folder.toLowerCase() + "/" + jsonInput.toLowerCase() + ".json");
			if (ModAssets.songs.indexOf(folder.toLowerCase()) >= 0 && modChart == null)
				throw "This mod does not include the selected difficulty.";
			rawJson = modChart != null ? modChart : Assets.getText(Paths.json(folder.toLowerCase() + '/' + jsonInput.toLowerCase()));
			#else
			rawJson = Assets.getText(Paths.json(folder.toLowerCase() + '/' + jsonInput.toLowerCase()));
			#end
		}
		catch (e:Dynamic)
		{
			warn('Could not load chart "' + jsonInput + '": ' + Std.string(e));
			return null;
		}
		return parseJSONshit(rawJson, jsonInput);
	}

	public static function parseJSONshit(rawJson:String, context:String = "autosave"):Null<SwagSong>
	{
		try
		{
			if (rawJson == null || rawJson.trim().length == 0)
				throw "Chart is empty.";
			// Older charts can contain trailing NUL bytes, but other trailing data is invalid.
			rawJson = rawJson.trim();
			while (rawJson.endsWith("\x00"))
				rawJson = rawJson.substr(0, rawJson.length - 1).trim();
			var data:Dynamic = Json.parse(rawJson);
			var song:Dynamic = data == null ? null : Reflect.field(data, "song");
			if (song == null || !Std.isOfType(song.song, String) || StringTools.trim(song.song).length == 0
				|| !Std.isOfType(song.notes, Array) || !positiveInt(song.bpm))
				throw "Expected song name, notes array and positive integer BPM.";
			if (song.speed == null)
				song.speed = 1;
			if (!number(song.speed) || song.speed <= 0)
				throw "Scroll speed must be positive.";
			if (song.needsVoices == null)
				song.needsVoices = true;
			if (song.player1 == null)
				song.player1 = "bf";
			if (song.player2 == null)
				song.player2 = "dad";
			if (!Std.isOfType(song.needsVoices, Bool) || !Std.isOfType(song.player1, String)
				|| !Std.isOfType(song.player2, String) || song.player1.length == 0 || song.player2.length == 0)
				throw "Invalid voice or character settings.";
			if (song.stage != null && !Std.isOfType(song.stage, String))
				throw "Stage must be a name string.";

			var absoluteNoteLanes:Bool = song.format == "psych_v1";
			var sections:Array<Dynamic> = cast song.notes;
			for (section in sections)
			{
				if (section == null || !Std.isOfType(section.sectionNotes, Array)
					|| !positiveInt(section.lengthInSteps) || !Std.isOfType(section.mustHitSection, Bool))
					throw "Invalid section: expected notes, lengthInSteps and mustHitSection.";
				if (section.changeBPM == null)
					section.changeBPM = false;
				if (section.altAnim == null)
					section.altAnim = false;
				if (section.typeOfSection == null)
					section.typeOfSection = 0;
				if (section.bpm == null)
					section.bpm = song.bpm;
				if (!Std.isOfType(section.changeBPM, Bool) || !Std.isOfType(section.altAnim, Bool)
					|| (section.changeBPM && !positiveInt(section.bpm)))
					throw "Invalid section BPM or animation settings.";
				var notes:Array<Dynamic> = cast section.sectionNotes;
				for (entry in notes)
				{
					if (!Std.isOfType(entry, Array))
						throw "Note must be an array.";
					var note:Array<Dynamic> = cast entry;
					if (note.length < 3 || !number(note[0]) || note[0] < 0
						|| !number(note[1]) || note[1] != Math.floor(note[1]) || note[1] < 0 || note[1] > 7
						|| !number(note[2]) || note[2] < 0)
						throw "Invalid note: expected [time >= 0, lane 0-7, sustain >= 0].";
					// Psych 1.x stores player lanes first, independently of camera sections.
					if (absoluteNoteLanes && !section.mustHitSection)
						note[1] = (Std.int(note[1]) + 4) % 8;
				}
			}
			if (absoluteNoteLanes)
				song.format = "chud_v1";
			var parsed:SwagSong = cast song;
			parsed.validScore = true;
			return parsed;
		}
		catch (e:Dynamic)
		{
			warn('Invalid chart "' + context + '": ' + Std.string(e));
			return null;
		}
	}

	static function number(value:Dynamic):Bool
	{
		return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
	}

	static function positiveInt(value:Dynamic):Bool
	{
		return number(value) && value > 0 && value == Math.floor(value);
	}

	public static function warn(message:String):Void
	{
		lastError = message;
		FlxG.log.warn(message);
		var state = FlxG.state;
		if (state == null)
			return;
		var text = new FlxText(16, FlxG.height - 100, FlxG.width - 32, "WARNING: " + message, 18);
		text.scrollFactor.set();
		text.setFormat(null, 18, 0xFFFFFF00, LEFT, OUTLINE, 0xFF000000);
		text.cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		state.add(text);
		new FlxTimer().start(8, function(_)
		{
			if (FlxG.state == state)
			{
				state.remove(text, true);
				text.destroy();
			}
		});
	}

	public static function showPendingWarning():Void
	{
		if (pendingWarning != null)
		{
			var message = pendingWarning;
			pendingWarning = null;
			warn(message);
		}
	}
}
