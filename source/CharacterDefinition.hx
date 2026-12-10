package;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import haxe.Json;
import openfl.utils.Assets;

class CharacterDefinition
{
	public static function readVector(value:Dynamic, field:String):Array<Float>
	{
		if (value == null)
			return [0, 0];
		if (!Std.isOfType(value, Array))
			throw 'Character $field must be [x, y].';
		var values:Array<Dynamic> = cast value;
		if (values.length != 2 || !number(values[0]) || !number(values[1]))
			throw 'Character $field must contain two numbers.';
		return [values[0], values[1]];
	}

	public static function load(name:String):Null<FlxSprite>
	{
		var path = Paths.json("characters/" + name, "shared");
		#if windows
		var modData = ModAssets.text("characters/" + name + ".json");
		#else
		var modData:String = null;
		#end
		if (modData == null && !Assets.exists(path))
			return null;
		var sprite = new FlxSprite();
		try
		{
			var data:Dynamic = Json.parse(modData != null ? modData : Assets.getText(path));
			#if windows
			populate(sprite, data, true, modData != null ? ModAssets.atlas(data.image) : null);
			#else
			populate(sprite, data);
			#end
			return sprite;
		}
		catch (e:Dynamic)
		{
			sprite.destroy();
			Song.warn('Could not load character "' + name + '": ' + Std.string(e));
			return null;
		}
	}

	public static function readData(name:String):Dynamic
	{
		#if windows
		var modData = ModAssets.text("characters/" + name + ".json");
		if (modData != null)
			return Json.parse(modData);
		#end
		return Json.parse(Assets.getText(Paths.json("characters/" + name, "shared")));
	}

	public static function addAvailableCharacters(characters:Array<String>):Void
	{
		#if windows
		if (ModAssets.directory != null)
		{
			var folder = haxe.io.Path.join([ModAssets.directory, "characters"]);
			if (sys.FileSystem.exists(folder))
				for (file in sys.FileSystem.readDirectory(folder))
					if (StringTools.endsWith(file, ".json"))
					{
						var name = file.substr(0, file.length - 5);
						if (characters.indexOf(name) < 0)
							characters.push(name);
					}
		}
		#end
		var prefix = "shared:assets/shared/data/characters/";
		for (asset in Assets.list(TEXT))
			if (StringTools.startsWith(asset, prefix) && StringTools.endsWith(asset, ".json"))
			{
				var name = asset.substring(prefix.length, asset.length - 5);
				if (characters.indexOf(name) == -1)
					characters.push(name);
			}
	}

	public static function validateData(data:Dynamic, requireGameplayAnimations:Bool = true):Void
	{
		if (data == null || !Std.isOfType(data.image, String) || !Std.isOfType(data.animations, Array))
			throw "Expected image and animations.";
		var animations:Array<Dynamic> = cast data.animations;
		var names:Array<String> = [];
		for (anim in animations)
		{
			if (anim == null || !Std.isOfType(anim.name, String) || !Std.isOfType(anim.prefix, String))
				throw "Each animation needs a name and atlas prefix.";
			if (StringTools.trim(anim.name).length == 0 || StringTools.trim(anim.prefix).length == 0 || names.indexOf(anim.name) != -1)
				throw 'Animation names and prefixes must be nonempty and names must be unique.';
			names.push(anim.name);
			var fps = anim.fps == null ? 24 : anim.fps;
			if (!Std.isOfType(fps, Int) || fps <= 0)
				throw "Animation FPS must be a positive integer.";
			var loop = anim.loop == null ? false : anim.loop;
			if (!Std.isOfType(loop, Bool))
				throw "Animation loop must be a boolean.";
			if (anim.offsets != null)
			{
				if (!Std.isOfType(anim.offsets, Array))
					throw 'Offsets for "' + anim.name + '" must be [x, y].';
				var offsets:Array<Dynamic> = cast anim.offsets;
				if (offsets.length != 2 || !number(offsets[0]) || !number(offsets[1]))
					throw 'Offsets for "' + anim.name + '" must be [x, y].';
			}
			if (anim.indices != null)
			{
				if (!Std.isOfType(anim.indices, Array))
					throw 'Indices for "' + anim.name + '" must be an array.';
				var values:Array<Dynamic> = cast anim.indices;
				for (value in values)
				{
					if (!Std.isOfType(value, Int) || value < 0)
						throw 'Indices for "' + anim.name + '" must be non-negative integers.';
				}
				if (values.length == 0)
					throw 'Indices for "' + anim.name + '" cannot be empty.';
			}
		}
		if (requireGameplayAnimations)
			for (required in ["idle", "singLEFT", "singDOWN", "singUP", "singRIGHT"])
				if (names.indexOf(required) == -1)
					throw 'Missing required animation "' + required + '".';
	}

	public static function populate(sprite:FlxSprite, data:Dynamic, requireGameplayAnimations:Bool = true, ?atlas:FlxAtlasFrames):Void
	{
		validateData(data, requireGameplayAnimations);
		var image:String = data.image;
		if (atlas == null)
		{
			if (!Assets.exists(Paths.image(image, "shared")) || !Assets.exists(Paths.file('images/$image.xml', TEXT, "shared")))
				throw 'Missing PNG or XML atlas for "' + image + '" in shared images.';
			atlas = Paths.getSparrowAtlas(image, "shared");
		}
		sprite.frames = atlas;
		if (sprite.frames == null)
			throw "Missing or invalid character atlas.";
		var animations:Array<Dynamic> = cast data.animations;
		for (anim in animations)
		{
			var fps:Int = anim.fps == null ? 24 : anim.fps;
			var loop:Bool = anim.loop == null ? false : anim.loop;
			if (anim.indices != null)
				sprite.animation.addByIndices(anim.name, anim.prefix, cast anim.indices, "", fps, loop);
			else
				sprite.animation.addByPrefix(anim.name, anim.prefix, fps, loop);
			var animation = sprite.animation.getByName(anim.name);
			if (animation == null || animation.frames.length == 0)
				throw 'Atlas has no frames for "' + anim.prefix + '".';
			if (anim.indices != null && animation.frames.length != (cast anim.indices : Array<Dynamic>).length)
				throw 'Some indices for "' + anim.name + '" do not exist in the atlas.';
		}
	}

	static function number(value:Dynamic):Bool
	{
		return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
	}
}
