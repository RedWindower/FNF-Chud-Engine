package;

import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import haxe.Json;
import openfl.utils.Assets;

class StageDefinition extends FlxTypedGroup<FlxSprite>
{
	public var cameraZoom:Float = 0.9;
	public var boyfriendPosition:Array<Float>;
	public var opponentPosition:Array<Float>;
	public var girlfriendPosition:Array<Float>;
	public var hideGirlfriend:Bool = false;
	public var cameraBoyfriend:Array<Float>;
	public var cameraOpponent:Array<Float>;
	public var cameraGirlfriend:Array<Float>;

	static function position(value:Dynamic):Array<Float>
	{
		if (value == null)
			return null;
		if (!Std.isOfType(value, Array))
			throw "Stage position must be [x, y].";
		var values:Array<Dynamic> = cast value;
		if (values.length != 2 || !number(values[0]) || !number(values[1]))
			throw "Stage position must be numeric [x, y].";
		return [values[0], values[1]];
	}

	public static function load(name:String):Null<StageDefinition>
	{
		var stage = new StageDefinition();
		try
		{
			var path = Paths.json("stages/" + name, "shared");
			#if windows
			var modData = ModAssets.text("stages/" + name + ".json");
			#else
			var modData:String = null;
			#end
			if (modData == null && !Assets.exists(path))
				throw "Missing stage definition.";
			var data:Dynamic = Json.parse(modData != null ? modData : Assets.getText(path));
			if (data == null || !Std.isOfType(data.layers, Array))
				throw "Expected a layers array.";
			if (data.zoom != null)
			{
				if (!number(data.zoom) || data.zoom <= 0 || data.zoom > 4)
					throw "Zoom must be greater than zero and at most four.";
				stage.cameraZoom = data.zoom;
			}
			var layers:Array<Dynamic> = cast data.layers;
			stage.boyfriendPosition = position(data.boyfriend);
			stage.opponentPosition = position(data.opponent);
			stage.girlfriendPosition = position(data.girlfriend);
			stage.cameraBoyfriend = position(data.cameraBoyfriend);
			stage.cameraOpponent = position(data.cameraOpponent);
			stage.cameraGirlfriend = position(data.cameraGirlfriend);
			stage.hideGirlfriend = data.hideGirlfriend == true;
			for (layer in layers)
			{
				if (layer == null || !Std.isOfType(layer.image, String) || !number(layer.x) || !number(layer.y))
					throw "Each layer needs an image and numeric x/y positions.";
				var image:String = layer.image;
				var path = Paths.image(image, "shared");
				#if windows
				var modImage = modData != null ? ModAssets.path("images/" + image + ".png") : null;
				#else
				var modImage:String = null;
				#end
				if (modImage == null && !Assets.exists(path))
					throw 'Missing stage image "' + image + '".';
				var sprite = new FlxSprite(layer.x, layer.y);
				stage.add(sprite);
				#if windows
				if (modImage != null)
					sprite.loadGraphic(openfl.display.BitmapData.fromFile(modImage));
				else
				#end
					sprite.loadGraphic(path);
				if (layer.scale != null)
				{
					if (Std.isOfType(layer.scale, Array))
					{
						var values = position(layer.scale);
						if (values[0] <= 0 || values[1] <= 0)
							throw "Layer scale must be positive.";
						sprite.scale.set(values[0], values[1]);
					}
					else
					{
						if (!number(layer.scale) || layer.scale <= 0)
							throw "Layer scale must be positive.";
						sprite.scale.set(layer.scale, layer.scale);
					}
					sprite.updateHitbox();
				}
				if (layer.scroll != null)
				{
					if (Std.isOfType(layer.scroll, Array))
					{
						var values = position(layer.scroll);
						sprite.scrollFactor.set(values[0], values[1]);
					}
					else
					{
						if (!number(layer.scroll))
							throw "Layer scroll must be numeric.";
						sprite.scrollFactor.set(layer.scroll, layer.scroll);
					}
				}
				if (layer.alpha != null)
				{
					if (!number(layer.alpha) || layer.alpha < 0 || layer.alpha > 1)
						throw "Layer alpha must be between zero and one.";
					sprite.alpha = layer.alpha;
				}
				sprite.flipX = layer.flipX == true;
				sprite.flipY = layer.flipY == true;
				if (layer.angle != null)
				{
					if (!number(layer.angle))
						throw "Layer angle must be numeric.";
					sprite.angle = layer.angle;
				}
				if (layer.color != null)
				{
					if (!Std.isOfType(layer.color, String) || !~/^[A-Fa-f0-9]{6}$/.match(layer.color))
						throw "Layer color must be six hexadecimal digits.";
					var color = Std.parseInt("0xff" + layer.color);
					if (color == null)
						throw "Invalid layer color.";
					sprite.color = color;
				}
				sprite.antialiasing = true;
				sprite.active = false;
			}
			return stage;
		}
		catch (e:Dynamic)
		{
			stage.destroy();
			Song.warn('Could not load stage "' + name + '": ' + Std.string(e));
			return null;
		}
	}

	static function number(value:Dynamic):Bool
	{
		return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
	}
}
