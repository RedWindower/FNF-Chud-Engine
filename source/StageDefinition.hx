package;

import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import haxe.Json;
import openfl.utils.Assets;

class StageDefinition extends FlxTypedGroup<FlxSprite>
{
	public var cameraZoom:Float = 0.9;

	public static function load(name:String):Null<StageDefinition>
	{
		var stage = new StageDefinition();
		try
		{
			var path = Paths.json("stages/" + name, "shared");
			if (!Assets.exists(path))
				throw "Missing stage definition.";
			var data:Dynamic = Json.parse(Assets.getText(path));
			if (data == null || !Std.isOfType(data.layers, Array))
				throw "Expected a layers array.";
			if (data.zoom != null)
			{
				if (!number(data.zoom) || data.zoom <= 0 || data.zoom > 4)
					throw "Zoom must be greater than zero and at most four.";
				stage.cameraZoom = data.zoom;
			}
			var layers:Array<Dynamic> = cast data.layers;
			for (layer in layers)
			{
				if (layer == null || !Std.isOfType(layer.image, String) || !number(layer.x) || !number(layer.y))
					throw "Each layer needs an image and numeric x/y positions.";
				var image:String = layer.image;
				var path = Paths.image(image, "shared");
				if (!Assets.exists(path))
					throw 'Missing stage image "' + image + '".';
				var sprite = new FlxSprite(layer.x, layer.y);
				stage.add(sprite);
				sprite.loadGraphic(path);
				if (layer.scale != null)
				{
					if (!number(layer.scale) || layer.scale <= 0)
						throw "Layer scale must be positive.";
					sprite.scale.set(layer.scale, layer.scale);
					sprite.updateHitbox();
				}
				if (layer.scroll != null)
				{
					if (!number(layer.scroll))
						throw "Layer scroll must be numeric.";
					sprite.scrollFactor.set(layer.scroll, layer.scroll);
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
