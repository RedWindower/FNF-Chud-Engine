package;

import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import haxe.Json;
import openfl.display.BitmapData;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

typedef CharacterAnimData =
{
	var anim:String;
	var name:String;
	var fps:Int;
	var loop:Bool;
	var indices:Array<Int>;
	var offsets:Array<Int>;
}

typedef CharacterData =
{
	var name:String;
	var image:String;
	var atlasType:String;
	var scale:Float;
	var flipX:Bool;
	var noAntialiasing:Bool;
	var singDuration:Float;
	var healthIcon:String;
	var healthbarColors:Array<Int>;
	var position:Array<Float>;
	var cameraPosition:Array<Float>;
	var animations:Array<CharacterAnimData>;
}

typedef StageSpriteData =
{
	var name:String;
	var image:String;
	var library:String;
	var x:Float;
	var y:Float;
	var scrollX:Float;
	var scrollY:Float;
	var scaleX:Float;
	var scaleY:Float;
	var alpha:Float;
	var antialiasing:Bool;
	var flipX:Bool;
	var flipY:Bool;
	var layer:String;
	var animated:Bool;
	var animName:String;
	var animPrefix:String;
	var animFps:Int;
	var animLoop:Bool;
}

typedef StageData =
{
	var name:String;
	var defaultZoom:Float;
	var isPixelStage:Bool;
	var boyfriend:Array<Float>;
	var girlfriend:Array<Float>;
	var opponent:Array<Float>;
	var hideGirlfriend:Bool;
	var cameraBoyfriend:Array<Float>;
	var cameraOpponent:Array<Float>;
	var cameraGirlfriend:Array<Float>;
	var sprites:Array<StageSpriteData>;
}

class EditorData
{
	public static function safeParseInt(str:String, fallback:Int = 0):Int
	{
		if (str == null)
			return fallback;
		var parsed:Null<Int> = Std.parseInt(str.trim());
		return parsed != null ? parsed : fallback;
	}

	public static function safeParseFloat(str:String, fallback:Float = 0):Float
	{
		if (str == null)
			return fallback;
		var parsed:Float = Std.parseFloat(str.trim());
		return Math.isNaN(parsed) ? fallback : parsed;
	}

	public static function normalizeCharacterData(raw:Dynamic, fallbackName:String = 'bf'):CharacterData
	{
		var data:CharacterData = {
			name: fallbackName,
			image: 'BOYFRIEND',
			atlasType: 'sparrow',
			scale: 1,
			flipX: false,
			noAntialiasing: false,
			singDuration: 4,
			healthIcon: fallbackName,
			healthbarColors: [161, 161, 161],
			position: [0, 0],
			cameraPosition: [0, 0],
			animations: []
		};

		if (raw == null)
			return data;

		if (Reflect.hasField(raw, 'name') && raw.name != null)
			data.name = Std.string(raw.name);
		if (Reflect.hasField(raw, 'image') && raw.image != null)
			data.image = Std.string(raw.image);
		if (Reflect.hasField(raw, 'atlasType') && raw.atlasType != null)
			data.atlasType = Std.string(raw.atlasType).toLowerCase();
		if (Reflect.hasField(raw, 'scale') && raw.scale != null && !Math.isNaN(raw.scale) && raw.scale > 0)
			data.scale = raw.scale;
		if (Reflect.hasField(raw, 'flipX') && raw.flipX != null)
			data.flipX = raw.flipX;
		if (Reflect.hasField(raw, 'noAntialiasing') && raw.noAntialiasing != null)
			data.noAntialiasing = raw.noAntialiasing;
		if (Reflect.hasField(raw, 'singDuration') && raw.singDuration != null && !Math.isNaN(raw.singDuration))
			data.singDuration = raw.singDuration;
		if (Reflect.hasField(raw, 'healthIcon') && raw.healthIcon != null)
			data.healthIcon = Std.string(raw.healthIcon);

		if (Reflect.hasField(raw, 'healthbarColors') && Std.is(raw.healthbarColors, Array))
		{
			var cols:Array<Dynamic> = cast raw.healthbarColors;
			if (cols.length >= 3)
				data.healthbarColors = [Std.int(cols[0]), Std.int(cols[1]), Std.int(cols[2])];
		}

		if (Reflect.hasField(raw, 'position') && Std.is(raw.position, Array))
		{
			var pos:Array<Dynamic> = cast raw.position;
			if (pos.length >= 2)
				data.position = [pos[0], pos[1]];
		}

		if (Reflect.hasField(raw, 'cameraPosition') && Std.is(raw.cameraPosition, Array))
		{
			var cam:Array<Dynamic> = cast raw.cameraPosition;
			if (cam.length >= 2)
				data.cameraPosition = [cam[0], cam[1]];
		}

		if (Reflect.hasField(raw, 'animations') && Std.is(raw.animations, Array))
		{
			var anims:Array<Dynamic> = cast raw.animations;
			for (a in anims)
			{
				if (a == null)
					continue;
				var indices:Array<Int> = [];
				if (Reflect.hasField(a, 'indices') && Std.is(a.indices, Array))
				{
					var rawIdx:Array<Dynamic> = cast a.indices;
					for (idx in rawIdx)
					{
						var parsedIdx = Std.parseInt(Std.string(idx));
						if (parsedIdx != null)
							indices.push(parsedIdx);
					}
				}
				var offsets:Array<Int> = [0, 0];
				if (Reflect.hasField(a, 'offsets') && Std.is(a.offsets, Array))
				{
					var rawOff:Array<Dynamic> = cast a.offsets;
					if (rawOff.length >= 2)
						offsets = [Std.int(rawOff[0]), Std.int(rawOff[1])];
				}
				data.animations.push({
					anim: Reflect.hasField(a, 'anim') && a.anim != null ? Std.string(a.anim) : 'idle',
					name: Reflect.hasField(a, 'name') && a.name != null ? Std.string(a.name) : '',
					fps: Reflect.hasField(a, 'fps') && a.fps != null ? Std.int(a.fps) : 24,
					loop: Reflect.hasField(a, 'loop') && a.loop != null ? cast a.loop : false,
					indices: indices,
					offsets: offsets
				});
			}
		}

		return data;
	}

	public static function normalizeStageData(raw:Dynamic, fallbackName:String = 'stage'):StageData
	{
		var data:StageData = {
			name: fallbackName,
			defaultZoom: 0.9,
			isPixelStage: false,
			boyfriend: [770, 450],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hideGirlfriend: false,
			cameraBoyfriend: [0, 0],
			cameraOpponent: [0, 0],
			cameraGirlfriend: [0, 0],
			sprites: []
		};

		if (raw == null)
			return data;

		if (Reflect.hasField(raw, 'name') && raw.name != null)
			data.name = Std.string(raw.name);
		if (Reflect.hasField(raw, 'defaultZoom') && raw.defaultZoom != null && !Math.isNaN(raw.defaultZoom) && raw.defaultZoom > 0)
			data.defaultZoom = raw.defaultZoom;
		if (Reflect.hasField(raw, 'isPixelStage') && raw.isPixelStage != null)
			data.isPixelStage = raw.isPixelStage;
		if (Reflect.hasField(raw, 'hideGirlfriend') && raw.hideGirlfriend != null)
			data.hideGirlfriend = raw.hideGirlfriend;

		if (Reflect.hasField(raw, 'boyfriend') && Std.is(raw.boyfriend, Array))
		{
			var p:Array<Dynamic> = cast raw.boyfriend;
			if (p.length >= 2)
				data.boyfriend = [p[0], p[1]];
		}
		if (Reflect.hasField(raw, 'girlfriend') && Std.is(raw.girlfriend, Array))
		{
			var p:Array<Dynamic> = cast raw.girlfriend;
			if (p.length >= 2)
				data.girlfriend = [p[0], p[1]];
		}
		if (Reflect.hasField(raw, 'opponent') && Std.is(raw.opponent, Array))
		{
			var p:Array<Dynamic> = cast raw.opponent;
			if (p.length >= 2)
				data.opponent = [p[0], p[1]];
		}
		if (Reflect.hasField(raw, 'cameraBoyfriend') && Std.is(raw.cameraBoyfriend, Array))
		{
			var p:Array<Dynamic> = cast raw.cameraBoyfriend;
			if (p.length >= 2)
				data.cameraBoyfriend = [p[0], p[1]];
		}
		if (Reflect.hasField(raw, 'cameraOpponent') && Std.is(raw.cameraOpponent, Array))
		{
			var p:Array<Dynamic> = cast raw.cameraOpponent;
			if (p.length >= 2)
				data.cameraOpponent = [p[0], p[1]];
		}
		if (Reflect.hasField(raw, 'cameraGirlfriend') && Std.is(raw.cameraGirlfriend, Array))
		{
			var p:Array<Dynamic> = cast raw.cameraGirlfriend;
			if (p.length >= 2)
				data.cameraGirlfriend = [p[0], p[1]];
		}

		if (Reflect.hasField(raw, 'sprites') && Std.is(raw.sprites, Array))
		{
			var list:Array<Dynamic> = cast raw.sprites;
			for (s in list)
			{
				if (s == null)
					continue;
				data.sprites.push({
					name: Reflect.hasField(s, 'name') && s.name != null ? Std.string(s.name) : 'sprite',
					image: Reflect.hasField(s, 'image') && s.image != null ? Std.string(s.image) : 'stageback',
					library: Reflect.hasField(s, 'library') && s.library != null ? Std.string(s.library) : 'shared',
					x: Reflect.hasField(s, 'x') && s.x != null ? s.x : 0,
					y: Reflect.hasField(s, 'y') && s.y != null ? s.y : 0,
					scrollX: Reflect.hasField(s, 'scrollX') && s.scrollX != null ? s.scrollX : 1,
					scrollY: Reflect.hasField(s, 'scrollY') && s.scrollY != null ? s.scrollY : 1,
					scaleX: Reflect.hasField(s, 'scaleX') && s.scaleX != null ? s.scaleX : 1,
					scaleY: Reflect.hasField(s, 'scaleY') && s.scaleY != null ? s.scaleY : 1,
					alpha: Reflect.hasField(s, 'alpha') && s.alpha != null ? s.alpha : 1,
					antialiasing: Reflect.hasField(s, 'antialiasing') && s.antialiasing != null ? cast s.antialiasing : true,
					flipX: Reflect.hasField(s, 'flipX') && s.flipX != null ? cast s.flipX : false,
					flipY: Reflect.hasField(s, 'flipY') && s.flipY != null ? cast s.flipY : false,
					layer: Reflect.hasField(s, 'layer') && s.layer != null ? Std.string(s.layer) : 'bg',
					animated: Reflect.hasField(s, 'animated') && s.animated != null ? cast s.animated : false,
					animName: Reflect.hasField(s, 'animName') && s.animName != null ? Std.string(s.animName) : 'idle',
					animPrefix: Reflect.hasField(s, 'animPrefix') && s.animPrefix != null ? Std.string(s.animPrefix) : '',
					animFps: Reflect.hasField(s, 'animFps') && s.animFps != null ? Std.int(s.animFps) : 24,
					animLoop: Reflect.hasField(s, 'animLoop') && s.animLoop != null ? cast s.animLoop : true
				});
			}
		}

		return data;
	}

	public static function loadCharacterJson(charName:String):CharacterData
	{
		var rawText:String = null;
		var assetPath = Paths.json('characters/' + charName);
		if (OpenFlAssets.exists(assetPath, TEXT))
			rawText = OpenFlAssets.getText(assetPath);

		#if sys
		if (rawText == null)
		{
			var diskPaths = [
				'assets/preload/data/characters/' + charName + '.json',
				'assets/data/characters/' + charName + '.json'
			];
			for (p in diskPaths)
			{
				if (FileSystem.exists(p))
				{
					rawText = File.getContent(p);
					break;
				}
			}
		}
		#end

		if (rawText == null || rawText.trim().length == 0)
			return null;

		try
		{
			var parsed = Json.parse(rawText);
			return normalizeCharacterData(parsed, charName);
		}
		catch (e:Dynamic)
		{
			trace('Failed to parse character JSON "' + charName + '": ' + e);
			return null;
		}
	}

	public static function loadStageJson(stageName:String):StageData
	{
		var rawText:String = null;
		var assetPath = Paths.json('stages/' + stageName);
		if (OpenFlAssets.exists(assetPath, TEXT))
			rawText = OpenFlAssets.getText(assetPath);

		#if sys
		if (rawText == null)
		{
			var diskPaths = [
				'assets/preload/data/stages/' + stageName + '.json',
				'assets/data/stages/' + stageName + '.json'
			];
			for (p in diskPaths)
			{
				if (FileSystem.exists(p))
				{
					rawText = File.getContent(p);
					break;
				}
			}
		}
		#end

		if (rawText == null || rawText.trim().length == 0)
			return null;

		try
		{
			var parsed = Json.parse(rawText);
			return normalizeStageData(parsed, stageName);
		}
		catch (e:Dynamic)
		{
			trace('Failed to parse stage JSON "' + stageName + '": ' + e);
			return null;
		}
	}

	public static function loadCharacterFrames(image:String, atlasType:String = 'sparrow'):FlxAtlasFrames
	{
		if (image == null || image.trim().length == 0)
			return null;

		var key = image.trim();
		if (key.startsWith('characters/'))
			key = key.substr('characters/'.length);

		var isPacker = atlasType != null && atlasType.toLowerCase() == 'packer';
		var ext = isPacker ? '.txt' : '.xml';

		var imgAsset = Paths.image('characters/' + key, 'shared');
		var descAsset = Paths.file('images/characters/' + key + ext, 'shared', TEXT);

		if (OpenFlAssets.exists(imgAsset, IMAGE) && OpenFlAssets.exists(descAsset, TEXT))
		{
			var descText = OpenFlAssets.getText(descAsset);
			if (isPacker)
				return FlxAtlasFrames.fromSpriteSheetPacker(imgAsset, descText);
			return FlxAtlasFrames.fromSparrow(imgAsset, descText);
		}

		// Try preload fallback
		var preloadImg = Paths.image('characters/' + key);
		var preloadDesc = Paths.file('images/characters/' + key + ext, null, TEXT);
		if (OpenFlAssets.exists(preloadImg, IMAGE) && OpenFlAssets.exists(preloadDesc, TEXT))
		{
			var descText = OpenFlAssets.getText(preloadDesc);
			if (isPacker)
				return FlxAtlasFrames.fromSpriteSheetPacker(preloadImg, descText);
			return FlxAtlasFrames.fromSparrow(preloadImg, descText);
		}

		#if sys
		var imgDiskPaths = [
			'assets/shared/images/characters/' + key + '.png',
			'assets/preload/images/characters/' + key + '.png',
			'assets/images/characters/' + key + '.png'
		];
		for (pngPath in imgDiskPaths)
		{
			var descPath = pngPath.substr(0, pngPath.length - 4) + ext;
			if (FileSystem.exists(pngPath) && FileSystem.exists(descPath))
			{
				var bmp = BitmapData.fromFile(pngPath);
				if (bmp != null)
				{
					var graphic = FlxGraphic.fromBitmapData(bmp, false, 'editor_char_' + key);
					graphic.persist = true;
					var descText = File.getContent(descPath);
					if (isPacker)
						return FlxAtlasFrames.fromSpriteSheetPacker(graphic, descText);
					return FlxAtlasFrames.fromSparrow(graphic, descText);
				}
			}
		}
		#end

		return null;
	}

	public static function loadStageGraphic(image:String, library:String = 'shared'):FlxGraphic
	{
		if (image == null || image.trim().length == 0)
			return null;

		var key = image.trim();
		var libs:Array<String> = [];
		if (library != null && library.trim().length > 0)
			libs.push(library.trim());
		if (libs.indexOf('shared') == -1)
			libs.push('shared');
		if (libs.indexOf('preload') == -1)
			libs.push('preload');

		for (lib in libs)
		{
			var path = lib == 'preload' ? Paths.image(key) : Paths.image(key, lib);
			if (OpenFlAssets.exists(path, IMAGE))
				return FlxG.bitmap.add(path);
		}

		#if sys
		for (lib in libs)
		{
			var diskPath = 'assets/' + lib + '/images/' + key + '.png';
			if (FileSystem.exists(diskPath))
			{
				var bmp = BitmapData.fromFile(diskPath);
				if (bmp != null)
				{
					var g = FlxGraphic.fromBitmapData(bmp, false, 'editor_stage_' + lib + '_' + key);
					g.persist = true;
					return g;
				}
			}
		}
		var fallbackDisk = 'assets/images/' + key + '.png';
		if (FileSystem.exists(fallbackDisk))
		{
			var bmp = BitmapData.fromFile(fallbackDisk);
			if (bmp != null)
			{
				var g = FlxGraphic.fromBitmapData(bmp, false, 'editor_stage_' + key);
				g.persist = true;
				return g;
			}
		}
		#end

		return null;
	}

	public static function loadStageFrames(image:String, library:String = 'shared'):FlxAtlasFrames
	{
		if (image == null || image.trim().length == 0)
			return null;

		var key = image.trim();
		var libs:Array<String> = [];
		if (library != null && library.trim().length > 0)
			libs.push(library.trim());
		if (libs.indexOf('shared') == -1)
			libs.push('shared');
		if (libs.indexOf('preload') == -1)
			libs.push('preload');

		for (lib in libs)
		{
			var imgPath = lib == 'preload' ? Paths.image(key) : Paths.image(key, lib);
			var xmlPath = lib == 'preload' ? Paths.file('images/' + key + '.xml', null, TEXT) : Paths.file('images/' + key + '.xml', lib, TEXT);
			if (OpenFlAssets.exists(imgPath, IMAGE) && OpenFlAssets.exists(xmlPath, TEXT))
				return FlxAtlasFrames.fromSparrow(imgPath, OpenFlAssets.getText(xmlPath));

			var txtPath = lib == 'preload' ? Paths.file('images/' + key + '.txt', null, TEXT) : Paths.file('images/' + key + '.txt', lib, TEXT);
			if (OpenFlAssets.exists(imgPath, IMAGE) && OpenFlAssets.exists(txtPath, TEXT))
				return FlxAtlasFrames.fromSpriteSheetPacker(imgPath, OpenFlAssets.getText(txtPath));
		}

		#if sys
		for (lib in libs)
		{
			var pngPath = 'assets/' + lib + '/images/' + key + '.png';
			var xmlPath = 'assets/' + lib + '/images/' + key + '.xml';
			if (FileSystem.exists(pngPath) && FileSystem.exists(xmlPath))
			{
				var bmp = BitmapData.fromFile(pngPath);
				if (bmp != null)
				{
					var g = FlxGraphic.fromBitmapData(bmp, false, 'editor_stage_anim_' + lib + '_' + key);
					g.persist = true;
					return FlxAtlasFrames.fromSparrow(g, File.getContent(xmlPath));
				}
			}
			var txtPath = 'assets/' + lib + '/images/' + key + '.txt';
			if (FileSystem.exists(pngPath) && FileSystem.exists(txtPath))
			{
				var bmp = BitmapData.fromFile(pngPath);
				if (bmp != null)
				{
					var g = FlxGraphic.fromBitmapData(bmp, false, 'editor_stage_anim_' + lib + '_' + key);
					g.persist = true;
					return FlxAtlasFrames.fromSpriteSheetPacker(g, File.getContent(txtPath));
				}
			}
		}
		#end

		return null;
	}

	public static function getCharacterList():Array<String>
	{
		var list:Array<String> = [];
		try
		{
			list = CoolUtil.coolTextFile(Paths.txt('data/characterList'));
		}
		catch (e:Dynamic)
		{
			list = ['bf', 'dad', 'gf'];
		}

		#if sys
		var dirs = ['assets/preload/data/characters', 'assets/data/characters'];
		for (dir in dirs)
		{
			if (FileSystem.exists(dir) && FileSystem.isDirectory(dir))
			{
				for (file in FileSystem.readDirectory(dir))
				{
					if (file.endsWith('.json'))
					{
						var name = file.substr(0, file.length - 5);
						if (list.indexOf(name) == -1)
							list.push(name);
					}
				}
			}
		}
		#end

		var cleaned:Array<String> = [];
		for (item in list)
		{
			var t = item.trim();
			if (t.length > 0 && cleaned.indexOf(t) == -1)
				cleaned.push(t);
		}
		return cleaned;
	}

	public static function getStageList():Array<String>
	{
		var list:Array<String> = [];
		try
		{
			list = CoolUtil.coolTextFile(Paths.txt('data/stageList'));
		}
		catch (e:Dynamic)
		{
			list = ['stage', 'halloween', 'philly', 'limo', 'mall', 'mallEvil', 'school', 'schoolEvil'];
		}

		#if sys
		var dirs = ['assets/preload/data/stages', 'assets/data/stages'];
		for (dir in dirs)
		{
			if (FileSystem.exists(dir) && FileSystem.isDirectory(dir))
			{
				for (file in FileSystem.readDirectory(dir))
				{
					if (file.endsWith('.json'))
					{
						var name = file.substr(0, file.length - 5);
						if (list.indexOf(name) == -1)
							list.push(name);
					}
				}
			}
		}
		#end

		var cleaned:Array<String> = [];
		for (item in list)
		{
			var t = item.trim();
			if (t.length > 0 && cleaned.indexOf(t) == -1)
				cleaned.push(t);
		}
		return cleaned;
	}

	public static function parseOffsetsText(raw:String):Map<String, Array<Float>>
	{
		var map = new Map<String, Array<Float>>();
		if (raw == null)
			return map;
		var lines = raw.trim().split('\n');
		for (line in lines)
		{
			var trimmed = line.trim();
			if (trimmed.length == 0)
				continue;
			var parts = trimmed.split(' ');
			if (parts.length >= 3)
			{
				var anim = parts[0].trim();
				var x = safeParseFloat(parts[1], 0);
				var y = safeParseFloat(parts[2], 0);
				if (anim.length > 0)
					map.set(anim, [x, y]);
			}
		}
		return map;
	}

	public static function parseIndices(str:String):Array<Int>
	{
		var result:Array<Int> = [];
		if (str == null || str.trim().length == 0)
			return result;
		var parts = str.split(',');
		for (p in parts)
		{
			var n = Std.parseInt(p.trim());
			if (n != null)
				result.push(n);
		}
		return result;
	}

	public static function detectXmlPrefixes(image:String):Array<String>
	{
		var prefixes:Array<String> = [];
		if (image == null || image.trim().length == 0)
			return prefixes;
		var key = image.trim();
		if (key.startsWith('characters/'))
			key = key.substr('characters/'.length);

		var xmlText:String = null;
		var assetXml = Paths.file('images/characters/' + key + '.xml', 'shared', TEXT);
		if (OpenFlAssets.exists(assetXml, TEXT))
			xmlText = OpenFlAssets.getText(assetXml);

		if (xmlText == null)
		{
			var preloadXml = Paths.file('images/characters/' + key + '.xml', null, TEXT);
			if (OpenFlAssets.exists(preloadXml, TEXT))
				xmlText = OpenFlAssets.getText(preloadXml);
		}

		#if sys
		if (xmlText == null)
		{
			var diskPaths = [
				'assets/shared/images/characters/' + key + '.xml',
				'assets/preload/images/characters/' + key + '.xml',
				'assets/images/characters/' + key + '.xml'
			];
			for (p in diskPaths)
			{
				if (FileSystem.exists(p))
				{
					xmlText = File.getContent(p);
					break;
				}
			}
		}
		#end

		if (xmlText == null || xmlText.length == 0)
			return prefixes;

		var pos:Int = 0;
		var needle = 'name="';
		while (true)
		{
			var start = xmlText.indexOf(needle, pos);
			if (start == -1)
				break;
			start += needle.length;
			var end = xmlText.indexOf('"', start);
			if (end == -1)
				break;
			var rawName = xmlText.substr(start, end - start).trim();
			pos = end + 1;

			// Strip trailing digits (frame numbers like 0000, 0001)
			var cut = rawName.length;
			while (cut > 0)
			{
				var c = rawName.charCodeAt(cut - 1);
				if (c >= 48 && c <= 57)
					cut--;
				else
					break;
			}
			var prefix = rawName.substr(0, cut);
			if (prefix.length > 0 && prefixes.indexOf(prefix) == -1)
				prefixes.push(prefix);
		}
		prefixes.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
		return prefixes;
	}

	public static function getDefaultCharacterData(charName:String):CharacterData
	{
		var jsonData = loadCharacterJson(charName);
		if (jsonData != null)
			return jsonData;

		var anims:Array<CharacterAnimData> = [];
		var data:CharacterData = {
			name: charName,
			image: 'BOYFRIEND',
			atlasType: 'sparrow',
			scale: 1,
			flipX: false,
			noAntialiasing: false,
			singDuration: 4,
			healthIcon: charName.split('-')[0],
			healthbarColors: [161, 161, 161],
			position: [0, 0],
			cameraPosition: [0, 0],
			animations: anims
		};

		inline function pushAnim(anim:String, name:String, fps:Int = 24, loop:Bool = false, ?indices:Array<Int>)
		{
			anims.push({
				anim: anim,
				name: name,
				fps: fps,
				loop: loop,
				indices: indices != null ? indices : [],
				offsets: [0, 0]
			});
		}

		switch (charName)
		{
			case 'bf':
				data.image = 'BOYFRIEND';
				data.flipX = true;
				data.healthIcon = 'bf';
				data.healthbarColors = [49, 176, 209];
				pushAnim('idle', 'BF idle dance');
				pushAnim('singUP', 'BF NOTE UP0');
				pushAnim('singLEFT', 'BF NOTE LEFT0');
				pushAnim('singRIGHT', 'BF NOTE RIGHT0');
				pushAnim('singDOWN', 'BF NOTE DOWN0');
				pushAnim('singUPmiss', 'BF NOTE UP MISS');
				pushAnim('singLEFTmiss', 'BF NOTE LEFT MISS');
				pushAnim('singRIGHTmiss', 'BF NOTE RIGHT MISS');
				pushAnim('singDOWNmiss', 'BF NOTE DOWN MISS');
				pushAnim('hey', 'BF HEY');
				pushAnim('firstDeath', 'BF dies');
				pushAnim('deathLoop', 'BF Dead Loop');
				pushAnim('deathConfirm', 'BF Dead confirm');
				pushAnim('scared', 'BF idle shaking', 24, true);

			case 'bf-christmas':
				data.image = 'bfChristmas';
				data.flipX = true;
				data.healthIcon = 'bf';
				data.healthbarColors = [49, 176, 209];
				pushAnim('idle', 'BF idle dance');
				pushAnim('singUP', 'BF NOTE UP0');
				pushAnim('singLEFT', 'BF NOTE LEFT0');
				pushAnim('singRIGHT', 'BF NOTE RIGHT0');
				pushAnim('singDOWN', 'BF NOTE DOWN0');
				pushAnim('singUPmiss', 'BF NOTE UP MISS');
				pushAnim('singLEFTmiss', 'BF NOTE LEFT MISS');
				pushAnim('singRIGHTmiss', 'BF NOTE RIGHT MISS');
				pushAnim('singDOWNmiss', 'BF NOTE DOWN MISS');
				pushAnim('hey', 'BF HEY');

			case 'bf-car':
				data.image = 'bfCar';
				data.flipX = true;
				data.healthIcon = 'bf';
				data.healthbarColors = [49, 176, 209];
				pushAnim('idle', 'BF idle dance');
				pushAnim('singUP', 'BF NOTE UP0');
				pushAnim('singLEFT', 'BF NOTE LEFT0');
				pushAnim('singRIGHT', 'BF NOTE RIGHT0');
				pushAnim('singDOWN', 'BF NOTE DOWN0');
				pushAnim('singUPmiss', 'BF NOTE UP MISS');
				pushAnim('singLEFTmiss', 'BF NOTE LEFT MISS');
				pushAnim('singRIGHTmiss', 'BF NOTE RIGHT MISS');
				pushAnim('singDOWNmiss', 'BF NOTE DOWN MISS');

			case 'bf-pixel':
				data.image = 'bfPixel';
				data.scale = 6;
				data.flipX = true;
				data.noAntialiasing = true;
				data.healthIcon = 'bf-pixel';
				data.healthbarColors = [123, 214, 246];
				pushAnim('idle', 'BF IDLE');
				pushAnim('singUP', 'BF UP NOTE');
				pushAnim('singLEFT', 'BF LEFT NOTE');
				pushAnim('singRIGHT', 'BF RIGHT NOTE');
				pushAnim('singDOWN', 'BF DOWN NOTE');
				pushAnim('singUPmiss', 'BF UP MISS');
				pushAnim('singLEFTmiss', 'BF LEFT MISS');
				pushAnim('singRIGHTmiss', 'BF RIGHT MISS');
				pushAnim('singDOWNmiss', 'BF DOWN MISS');

			case 'gf':
				data.image = 'GF_assets';
				data.healthIcon = 'gf';
				data.healthbarColors = [165, 0, 77];
				pushAnim('cheer', 'GF Cheer');
				pushAnim('singLEFT', 'GF left note');
				pushAnim('singRIGHT', 'GF Right Note');
				pushAnim('singUP', 'GF Up Note');
				pushAnim('singDOWN', 'GF Down Note');
				pushAnim('sad', 'gf sad', 24, false, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
				pushAnim('danceLeft', 'GF Dancing Beat', 24, false, [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
				pushAnim('danceRight', 'GF Dancing Beat', 24, false, [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);
				pushAnim('hairBlow', 'GF Dancing Beat Hair blowing', 24, true, [0, 1, 2, 3]);
				pushAnim('hairFall', 'GF Dancing Beat Hair Landing', 24, false, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]);
				pushAnim('scared', 'GF FEAR', 24, true);

			case 'gf-christmas':
				data.image = 'gfChristmas';
				data.healthIcon = 'gf';
				data.healthbarColors = [165, 0, 77];
				pushAnim('cheer', 'GF Cheer');
				pushAnim('singLEFT', 'GF left note');
				pushAnim('singRIGHT', 'GF Right Note');
				pushAnim('singUP', 'GF Up Note');
				pushAnim('singDOWN', 'GF Down Note');
				pushAnim('sad', 'gf sad', 24, false, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
				pushAnim('danceLeft', 'GF Dancing Beat', 24, false, [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
				pushAnim('danceRight', 'GF Dancing Beat', 24, false, [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);
				pushAnim('hairBlow', 'GF Dancing Beat Hair blowing', 24, true, [0, 1, 2, 3]);
				pushAnim('hairFall', 'GF Dancing Beat Hair Landing', 24, false, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]);
				pushAnim('scared', 'GF FEAR', 24, true);

			case 'gf-car':
				data.image = 'gfCar';
				data.healthIcon = 'gf';
				data.healthbarColors = [165, 0, 77];
				pushAnim('singUP', 'GF Dancing Beat Hair blowing CAR', 24, false, [0]);
				pushAnim('danceLeft', 'GF Dancing Beat Hair blowing CAR', 24, false, [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
				pushAnim('danceRight', 'GF Dancing Beat Hair blowing CAR', 24, false, [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);

			case 'gf-pixel':
				data.image = 'gfPixel';
				data.scale = 6;
				data.noAntialiasing = true;
				data.healthIcon = 'gf';
				data.healthbarColors = [165, 0, 77];
				pushAnim('singUP', 'GF IDLE', 24, false, [2]);
				pushAnim('danceLeft', 'GF IDLE', 24, false, [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
				pushAnim('danceRight', 'GF IDLE', 24, false, [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);

			case 'dad':
				data.image = 'DADDY_DEAREST';
				data.singDuration = 6.1;
				data.healthIcon = 'dad';
				data.healthbarColors = [175, 102, 206];
				pushAnim('idle', 'Dad idle dance');
				pushAnim('singUP', 'Dad Sing Note UP');
				pushAnim('singRIGHT', 'Dad Sing Note RIGHT');
				pushAnim('singDOWN', 'Dad Sing Note DOWN');
				pushAnim('singLEFT', 'Dad Sing Note LEFT');

			case 'spooky':
				data.image = 'spooky_kids_assets';
				data.healthIcon = 'spooky';
				data.healthbarColors = [213, 126, 0];
				pushAnim('singUP', 'spooky UP NOTE');
				pushAnim('singDOWN', 'spooky DOWN note');
				pushAnim('singLEFT', 'note sing left');
				pushAnim('singRIGHT', 'spooky sing right');
				pushAnim('danceLeft', 'spooky dance idle', 12, false, [0, 2, 6]);
				pushAnim('danceRight', 'spooky dance idle', 12, false, [8, 10, 12, 14]);

			case 'mom':
				data.image = 'Mom_Assets';
				data.healthIcon = 'mom';
				data.healthbarColors = [216, 85, 142];
				pushAnim('idle', 'Mom Idle');
				pushAnim('singUP', 'Mom Up Pose');
				pushAnim('singDOWN', 'MOM DOWN POSE');
				pushAnim('singLEFT', 'Mom Left Pose');
				pushAnim('singRIGHT', 'Mom Pose Left');

			case 'mom-car':
				data.image = 'momCar';
				data.healthIcon = 'mom';
				data.healthbarColors = [216, 85, 142];
				pushAnim('idle', 'Mom Idle');
				pushAnim('singUP', 'Mom Up Pose');
				pushAnim('singDOWN', 'MOM DOWN POSE');
				pushAnim('singLEFT', 'Mom Left Pose');
				pushAnim('singRIGHT', 'Mom Pose Left');

			case 'monster':
				data.image = 'Monster_Assets';
				data.healthIcon = 'monster';
				data.healthbarColors = [243, 255, 110];
				pushAnim('idle', 'monster idle');
				pushAnim('singUP', 'monster up note');
				pushAnim('singDOWN', 'monster down');
				pushAnim('singLEFT', 'Monster left note');
				pushAnim('singRIGHT', 'Monster Right note');

			case 'monster-christmas':
				data.image = 'monsterChristmas';
				data.healthIcon = 'monster';
				data.healthbarColors = [243, 255, 110];
				pushAnim('idle', 'monster idle');
				pushAnim('singUP', 'monster up note');
				pushAnim('singDOWN', 'monster down');
				pushAnim('singLEFT', 'Monster left note');
				pushAnim('singRIGHT', 'Monster Right note');

			case 'pico':
				data.image = 'Pico_FNF_assetss';
				data.flipX = true;
				data.healthIcon = 'pico';
				data.healthbarColors = [183, 216, 85];
				pushAnim('idle', 'Pico Idle Dance');
				pushAnim('singUP', 'pico Up note0');
				pushAnim('singDOWN', 'Pico Down Note0');
				pushAnim('singLEFT', 'Pico NOTE LEFT0');
				pushAnim('singRIGHT', 'Pico Note Right0');
				pushAnim('singUPmiss', 'pico Up note miss', 24, true);
				pushAnim('singDOWNmiss', 'Pico Down Note MISS', 24, true);
				pushAnim('singLEFTmiss', 'Pico NOTE LEFT miss');
				pushAnim('singRIGHTmiss', 'Pico Note Right Miss');

			case 'senpai':
				data.image = 'senpai';
				data.scale = 6;
				data.noAntialiasing = true;
				data.healthIcon = 'senpai';
				data.healthbarColors = [255, 170, 111];
				pushAnim('idle', 'Senpai Idle');
				pushAnim('singUP', 'SENPAI UP NOTE');
				pushAnim('singLEFT', 'SENPAI LEFT NOTE');
				pushAnim('singRIGHT', 'SENPAI RIGHT NOTE');
				pushAnim('singDOWN', 'SENPAI DOWN NOTE');

			case 'senpai-angry':
				data.image = 'senpai';
				data.scale = 6;
				data.noAntialiasing = true;
				data.healthIcon = 'senpai';
				data.healthbarColors = [255, 170, 111];
				pushAnim('idle', 'Angry Senpai Idle');
				pushAnim('singUP', 'Angry Senpai UP NOTE');
				pushAnim('singLEFT', 'Angry Senpai LEFT NOTE');
				pushAnim('singRIGHT', 'Angry Senpai RIGHT NOTE');
				pushAnim('singDOWN', 'Angry Senpai DOWN NOTE');

			case 'spirit':
				data.image = 'spirit';
				data.atlasType = 'packer';
				data.scale = 6;
				data.noAntialiasing = true;
				data.healthIcon = 'spirit';
				data.healthbarColors = [255, 60, 110];
				pushAnim('idle', 'idle spirit_');
				pushAnim('singUP', 'up_');
				pushAnim('singRIGHT', 'right_');
				pushAnim('singLEFT', 'left_');
				pushAnim('singDOWN', 'spirit down_');

			case 'parents-christmas':
				data.image = 'mom_dad_christmas_assets';
				data.healthIcon = 'parents';
				data.healthbarColors = [196, 94, 174];
				pushAnim('idle', 'Parent Christmas Idle');
				pushAnim('singUP', 'Parent Up Note Dad');
				pushAnim('singDOWN', 'Parent Down Note Dad');
				pushAnim('singLEFT', 'Parent Left Note Dad');
				pushAnim('singRIGHT', 'Parent Right Note Dad');
				pushAnim('singUP-alt', 'Parent Up Note Mom');
				pushAnim('singDOWN-alt', 'Parent Down Note Mom');
				pushAnim('singLEFT-alt', 'Parent Left Note Mom');
				pushAnim('singRIGHT-alt', 'Parent Right Note Mom');
		}

		// Load saved *Offsets.txt if available
		var offsetPath = Paths.txt('images/characters/' + charName + 'Offsets', 'shared');
		if (OpenFlAssets.exists(offsetPath, TEXT))
		{
			var offMap = parseOffsetsText(OpenFlAssets.getText(offsetPath));
			for (a in data.animations)
			{
				if (offMap.exists(a.anim))
				{
					var off = offMap.get(a.anim);
					a.offsets = [Std.int(off[0]), Std.int(off[1])];
				}
			}
		}

		return data;
	}

	public static function getDefaultStageData(stageName:String):StageData
	{
		var jsonData = loadStageJson(stageName);
		if (jsonData != null)
			return jsonData;

		var sprites:Array<StageSpriteData> = [];
		var data:StageData = {
			name: stageName,
			defaultZoom: 0.9,
			isPixelStage: false,
			boyfriend: [770, 450],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hideGirlfriend: false,
			cameraBoyfriend: [0, 0],
			cameraOpponent: [0, 0],
			cameraGirlfriend: [0, 0],
			sprites: sprites
		};

		inline function addSpr(name:String, image:String, lib:String, x:Float, y:Float, sx:Float = 1, sy:Float = 1, scx:Float = 1, scy:Float = 1,
				aa:Bool = true, layer:String = 'bg', animated:Bool = false, animName:String = 'idle', animPrefix:String = '', animFps:Int = 24,
				animLoop:Bool = true)
		{
			sprites.push({
				name: name,
				image: image,
				library: lib,
				x: x,
				y: y,
				scrollX: sx,
				scrollY: sy,
				scaleX: scx,
				scaleY: scy,
				alpha: 1,
				antialiasing: aa,
				flipX: false,
				flipY: false,
				layer: layer,
				animated: animated,
				animName: animName,
				animPrefix: animPrefix,
				animFps: animFps,
				animLoop: animLoop
			});
		}

		switch (stageName)
		{
			case 'halloween':
				data.defaultZoom = 1.05;
				addSpr('halloweenBG', 'halloween_bg', 'week2', -200, -100, 1, 1, 1, 1, true, 'bg', true, 'idle', 'halloweem bg0', 24, true);

			case 'philly':
				data.defaultZoom = 1.05;
				addSpr('sky', 'philly/sky', 'week3', -100, 0, 0.1, 0.1, 1, 1, true, 'bg');
				addSpr('city', 'philly/city', 'week3', -10, 0, 0.3, 0.3, 0.85, 0.85, true, 'bg');
				addSpr('streetBehind', 'philly/behindTrain', 'week3', -40, 50, 1, 1, 1, 1, true, 'bg');
				addSpr('street', 'philly/street', 'week3', -40, 50, 1, 1, 1, 1, true, 'bg');

			case 'limo':
				data.defaultZoom = 0.90;
				data.boyfriend = [1030, 230];
				addSpr('skyBG', 'limo/limoSunset', 'week4', -120, -50, 0.1, 0.1, 1, 1, true, 'bg');
				addSpr('bgLimo', 'limo/bgLimo', 'week4', -200, 480, 0.4, 0.4, 1, 1, true, 'bg', true, 'drive', 'background limo pink', 24, true);
				addSpr('limo', 'limo/limoDrive', 'week4', -120, 550, 1, 1, 1, 1, true, 'frontGF', true, 'drive', 'Limo stage', 24, true);

			case 'mall':
				data.defaultZoom = 0.80;
				data.boyfriend = [970, 450];
				addSpr('bgWalls', 'christmas/bgWalls', 'week5', -1000, -500, 0.2, 0.2, 0.8, 0.8, true, 'bg');
				addSpr('upperBoppers', 'christmas/upperBop', 'week5', -240, -90, 0.33, 0.33, 0.85, 0.85, true, 'bg', true, 'idle', 'Upper Crowd Bob', 24, false);
				addSpr('bgEscalator', 'christmas/bgEscalator', 'week5', -1100, -600, 0.3, 0.3, 0.9, 0.9, true, 'bg');
				addSpr('christmasTree', 'christmas/christmasTree', 'week5', 370, -250, 0.4, 0.4, 1, 1, true, 'bg');
				addSpr('bottomBoppers', 'christmas/bottomBop', 'week5', -300, 140, 0.9, 0.9, 1, 1, true, 'bg', true, 'idle', 'Bottom Level Boppers', 24, false);
				addSpr('fgSnow', 'christmas/fgSnow', 'week5', -600, 700, 1, 1, 1, 1, true, 'bg');
				addSpr('santa', 'christmas/santa', 'week5', -840, 150, 1, 1, 1, 1, true, 'bg', true, 'idle', 'santa idle in fear', 24, false);

			case 'mallEvil':
				data.defaultZoom = 1.05;
				data.boyfriend = [1090, 450];
				data.opponent = [100, 20];
				addSpr('evilBG', 'christmas/evilBG', 'week5', -400, -500, 0.2, 0.2, 0.8, 0.8, true, 'bg');
				addSpr('evilTree', 'christmas/evilTree', 'week5', 300, -300, 0.2, 0.2, 1, 1, true, 'bg');
				addSpr('evilSnow', 'christmas/evilSnow', 'week5', -200, 700, 1, 1, 1, 1, true, 'bg');

			case 'school':
				data.defaultZoom = 1.05;
				data.isPixelStage = true;
				data.boyfriend = [970, 670];
				data.girlfriend = [580, 430];
				data.opponent = [250, 460];
				addSpr('weebSky', 'weeb/weebSky', 'week6', 0, 0, 0.1, 0.1, 6, 6, false, 'bg');
				addSpr('weebSchool', 'weeb/weebSchool', 'week6', -200, 0, 0.6, 0.9, 6, 6, false, 'bg');
				addSpr('weebStreet', 'weeb/weebStreet', 'week6', -200, 0, 0.95, 0.95, 6, 6, false, 'bg');
				addSpr('weebTreesBack', 'weeb/weebTreesBack', 'week6', -30, 130, 0.9, 0.9, 4.8, 4.8, false, 'bg');

			case 'schoolEvil':
				data.defaultZoom = 1.05;
				data.isPixelStage = true;
				data.boyfriend = [970, 670];
				data.girlfriend = [580, 430];
				data.opponent = [-50, 200];
				addSpr('animatedEvilSchool', 'weeb/animatedEvilSchool', 'week6', 400, 200, 0.8, 0.9, 6, 6, false, 'bg', true, 'idle', 'background 2', 24, true);

			default:
				data.name = 'stage';
				data.defaultZoom = 0.9;
				addSpr('bg', 'stageback', 'shared', -600, -200, 0.9, 0.9, 1, 1, true, 'bg');
				addSpr('stageFront', 'stagefront', 'shared', -650, 600, 0.9, 0.9, 1.1, 1.1, true, 'bg');
				addSpr('stageCurtains', 'stagecurtains', 'shared', -500, -300, 1.3, 1.3, 0.9, 0.9, true, 'bg');
		}

		return data;
	}
}
