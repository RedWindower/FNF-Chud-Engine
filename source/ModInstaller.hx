package;

#if windows
import haxe.Json;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.Path;
import haxe.zip.Reader;
import sys.FileSystem;
import sys.io.File;
using StringTools;

class ModInstaller
{
	static function mkdir(path:String):Void
	{
		if (FileSystem.exists(path))
		{
			if (!FileSystem.isDirectory(path))
				throw 'Not a directory: $path';
			return;
		}
		var parent = Path.directory(path);
		if (parent != path && parent.length > 0)
			mkdir(parent);
		FileSystem.createDirectory(path);
	}

	static function safeName(name:String):String
	{
		name = name.replace("\\", "/");
		if (name.startsWith("/") || name.indexOf(":") >= 0 || name.indexOf("\x00") >= 0)
			throw "Unsafe archive path.";
		var reserved = ~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i;
		for (part in name.split("/"))
			if (part == "." || part == ".." || part.endsWith(".") || part.endsWith(" ")
				|| ~/[<>:"|?*]/.match(part) || reserved.match(part))
				throw 'Unsafe archive path: $name';
		return name;
	}

	public static function install(bytes:Bytes, id:Int):String
	{
		if (id <= 0)
			throw "Invalid mod file ID.";
		var entries = Reader.readZip(new BytesInput(bytes));
		var prefix:String = null;
		var total:Float = 0;
		var count = 0;
		for (entry in entries)
		{
			var name = safeName(entry.fileName);
			if (++count > 20000 || entry.fileSize < 0 || entry.fileSize > 256 * 1024 * 1024)
				throw "Mod archive contains too many files or an oversized file.";
			total += entry.fileSize;
			if (total > 1024.0 * 1024 * 1024)
				throw "Mod archive exceeds the 1 GiB extracted size limit.";
			var chart = ~/(?:^|\/)data\/[a-z0-9-]+\/[a-z0-9-]+\.json$/;
			if (chart.match(name))
			{
				var at = name.lastIndexOf("data/");
				var found = name.substr(0, at);
				if (prefix != null && prefix != found)
					throw "Archive contains multiple mod folders. Install them separately.";
				prefix = found;
			}
		}
		if (prefix == null)
			throw "No compatible Psych song charts found in this ZIP.";
		var content:Map<String, Bytes> = new Map<String, Bytes>();
		var seen:Map<String, Bool> = new Map<String, Bool>();
		var unsupported:Array<String> = [];
		for (entry in entries)
		{
			var name = safeName(entry.fileName);
			if (!name.startsWith(prefix) || name.endsWith("/"))
				continue;
			name = name.substr(prefix.length);
			if (name.endsWith(".lua") || name.endsWith(".hx") || name.endsWith(".frag"))
			{
				unsupported.push(name);
				continue;
			}
			if (!~/^(data|characters|stages|images|songs)\//.match(name))
				continue;
			if (!~/\.(json|png|xml|ogg)$/.match(name))
				continue;
			var key = name.toLowerCase();
			if (seen.exists(key))
				throw 'Duplicate archive file: $name';
			seen.set(key, true);
			var data = Reader.unzip(entry);
			if (data.length != entry.fileSize)
				throw 'Invalid archive file size: $name';
			content.set(name, data);
		}
		var songs:Array<String> = [];
		for (name in content.keys())
		{
			if (~/^characters\/[a-zA-Z0-9_-]+\.json$/.match(name))
			{
				var character:Dynamic = Json.parse(content.get(name).toString());
				if (character == null || !Std.isOfType(character.animations, Array))
					throw 'Invalid character: $name';
				var animations:Array<Dynamic> = cast character.animations;
				for (animation in animations)
				{
					if (animation == null || !Std.isOfType(animation.anim, String) || !Std.isOfType(animation.name, String))
						throw 'Invalid Psych character animation: $name';
					animation.prefix = animation.name;
					animation.name = animation.anim;
					if (Std.isOfType(animation.indices, Array) && (cast animation.indices : Array<Dynamic>).length == 0)
						Reflect.deleteField(animation, "indices");
				}
				CharacterDefinition.validateData(character);
				CharacterDefinition.readVector(character.position, "position");
				CharacterDefinition.readVector(character.camera_position, "camera_position");
				if (!content.exists("images/" + character.image + ".png") || !content.exists("images/" + character.image + ".xml"))
					throw 'Missing character atlas: $name';
				content.set(name, Bytes.ofString(Json.stringify(character)));
				continue;
			}
			if (~/^stages\/[a-zA-Z0-9_-]+\.json$/.match(name))
			{
				var stage:Dynamic = Json.parse(content.get(name).toString());
				if (stage == null || !Std.isOfType(stage.objects, Array))
					throw 'Only Psych 1.0 static object stages are supported: $name';
				var objects:Array<Dynamic> = cast stage.objects;
				var layers:Array<Dynamic> = [];
				for (object in objects)
				{
					if (object == null)
						throw 'Invalid stage object: $name';
					if (object.type == "dad" || object.type == "gf" || object.type == "boyfriend")
						continue;
					if (object.type != "sprite" || !Std.isOfType(object.image, String)
						|| !content.exists("images/" + object.image + ".png"))
						throw 'Unsupported or missing stage object: $name';
					if (!number(object.x) || !number(object.y))
						throw 'Invalid stage object position: $name';
					if (object.scale != null)
					{
						var values = vector(object.scale);
						if (values[0] <= 0 || values[1] <= 0)
							throw 'Invalid stage object scale: $name';
					}
					if (object.scroll != null)
						vector(object.scroll);
					layers.push(object);
				}
				for (value in [stage.boyfriend, stage.opponent, stage.girlfriend,
					stage.camera_boyfriend, stage.camera_opponent, stage.camera_girlfriend])
					if (value != null)
						vector(value);
				if (stage.defaultZoom != null && (!number(stage.defaultZoom) || stage.defaultZoom <= 0 || stage.defaultZoom > 4))
					throw 'Invalid stage zoom: $name';
				content.set(name, Bytes.ofString(Json.stringify({layers: layers, zoom: stage.defaultZoom,
					boyfriend: stage.boyfriend, opponent: stage.opponent, girlfriend: stage.girlfriend,
					cameraBoyfriend: stage.camera_boyfriend, cameraOpponent: stage.camera_opponent,
					cameraGirlfriend: stage.camera_girlfriend,
					hideGirlfriend: stage.hide_girlfriend})));
				continue;
			}
			var chart = ~/^data\/([a-z0-9][a-z0-9-]*)\/[a-z0-9-]+\.json$/;
			if (!chart.match(name))
				continue;
			var folder = chart.matched(1);
			var data:Dynamic = Json.parse(content.get(name).toString());
			if (data == null)
				throw 'Invalid Psych chart: $name';
			var song:Dynamic = Std.isOfType(data.song, String) ? data : data.song;
			if (song == null || !Std.isOfType(song.notes, Array))
				throw 'Invalid Psych chart: $name';
			if (!Std.isOfType(song.song, String) || song.song.toLowerCase() != folder)
				throw 'Chart song name must match its folder: $name';
			var sections:Array<Dynamic> = cast song.notes;
			for (section in sections)
			{
				if (section == null || !Std.isOfType(section.sectionNotes, Array))
					throw 'Invalid chart section: $name';
				if (section.lengthInSteps == null)
					section.lengthInSteps = section.sectionBeats == null ? 16 : section.sectionBeats * 4;
				var notes:Array<Dynamic> = cast section.sectionNotes;
				for (noteData in notes)
				{
					if (!Std.isOfType(noteData, Array))
						throw 'Invalid chart note: $name';
					var note:Array<Dynamic> = cast noteData;
					if (note.length > 3 && note[3] != null && note[3] != "" && note[3] != 0)
					{
						switch (note[3])
						{
							case "Alt Animation": note[3] = "alt";
							case "No Animation": note[3] = "no-animation";
							default: throw 'Unsupported custom note type in $name: ' + Std.string(note[3]);
						}
					}
				}
			}
			if (song.events != null)
				Reflect.deleteField(song, "events");
			if (song.stage == "stage" && !content.exists("stages/stage.json"))
				song.stage = null;
			if (song.stage != null && song.stage != "" && !content.exists("stages/" + song.stage + ".json"))
				throw 'Missing custom stage: ' + Std.string(song.stage);
			var builtins = ["bf", "dad", "gf", "bf-car", "bf-christmas", "bf-pixel", "gf-car", "gf-christmas",
				"gf-pixel", "spooky", "pico", "mom", "mom-car", "monster", "monster-christmas",
				"senpai", "senpai-angry", "spirit", "parents-christmas", "samel", "capbf"];
			for (character in [song.player1, song.player2])
				if (character != null && builtins.indexOf(character) < 0
					&& !content.exists("characters/" + character + ".json"))
					throw 'Missing custom character: ' + Std.string(character);
			if (!content.exists("songs/" + folder + "/Inst.ogg"))
				throw 'Missing Inst.ogg for $folder';
			if (song.needsVoices != false && !content.exists("songs/" + folder + "/Voices.ogg"))
				throw 'Missing Voices.ogg for $folder (split vocal tracks are not supported).';
			var converted = Json.stringify({song: song});
			if (Song.parseJSONshit(converted, name) == null)
				throw Song.lastError;
			content.set(name, Bytes.ofString(converted));
			if (songs.indexOf(folder) < 0)
				songs.push(folder);
		}
		songs.sort(Reflect.compare);
		var warning = "Basic-playability mode: Lua scripts, events, shaders, videos and custom UI are not supported.";
		if (unsupported.length > 0)
			warning += " Skipped: " + unsupported.join(", ");
		var destination = Path.join([Path.directory(Sys.programPath()), "mods", "installed", Std.string(id) + "-v2"]);
		if (FileSystem.exists(destination))
		{
			if (FileSystem.exists(Path.join([destination, "chud-mod.json"])))
				return destination;
			throw "An incomplete install exists. Remove or rename it before retrying.";
		}
		mkdir(destination);
		for (name in content.keys())
		{
			var output = Path.join([destination, name]);
			mkdir(Path.directory(output));
			File.saveBytes(output, content.get(name));
		}
		File.saveContent(Path.join([destination, "chud-mod.json"]), Json.stringify({songs: songs, warning: warning}));
		return destination;
	}

	static function number(value:Dynamic):Bool
	{
		return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
	}

	static function vector(value:Dynamic):Array<Float>
	{
		if (!Std.isOfType(value, Array))
			throw "Expected numeric [x, y].";
		var values:Array<Dynamic> = cast value;
		if (values.length != 2 || !number(values[0]) || !number(values[1]))
			throw "Expected numeric [x, y].";
		return [values[0], values[1]];
	}
}
#end
