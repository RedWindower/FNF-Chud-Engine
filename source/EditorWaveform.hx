package;

import flixel.FlxSprite;
import lime.media.AudioBuffer;
import lime.utils.Assets;
import openfl.geom.Rectangle;

class EditorWaveform extends FlxSprite
{
	var buffer:AudioBuffer;
	var lastStart:Float = -1;
	var lastDuration:Float = -1;
	var lastHeight:Int = -1;

	public function loadAudio(path:String):Bool
	{
		buffer = null;
		lastStart = -1;
		try
		{
			buffer = Assets.getAudioBuffer(path);
			if (buffer == null || buffer.data == null || buffer.data.length == 0)
				throw "The audio backend does not expose decoded PCM samples.";
			if ((buffer.bitsPerSample != 8 && buffer.bitsPerSample != 16)
				|| buffer.channels <= 0 || buffer.sampleRate <= 0)
				throw "Waveform requires 8-bit or 16-bit PCM audio.";
			return true;
		}
		catch (e:Dynamic)
		{
			buffer = null;
			visible = false;
			Song.warn("Waveform unavailable: " + Std.string(e));
			return false;
		}
	}

	public function render(startMs:Float, durationMs:Float, rows:Int):Void
	{
		if (buffer == null || rows <= 0 || durationMs <= 0)
			return;
		visible = true;
		if (startMs == lastStart && durationMs == lastDuration && rows == lastHeight)
			return;
		lastStart = startMs;
		lastDuration = durationMs;
		lastHeight = rows;
		makeGraphic(120, rows, 0x00000000, true);
		var bytesPerSample = Std.int(buffer.bitsPerSample / 8);
		var frameBytes = bytesPerSample * buffer.channels;
		var totalFrames = Std.int(buffer.data.length / frameBytes);
		var rect = new Rectangle(0, 0, 1, 1);
		for (row in 0...rows)
		{
			var from = Std.int(Math.max(0, (startMs + durationMs * row / rows) * buffer.sampleRate / 1000));
			var to = Std.int(Math.min(totalFrames, (startMs + durationMs * (row + 1) / rows) * buffer.sampleRate / 1000));
			var stride = Std.int(Math.max(1, Math.ceil((to - from) / 256)));
			var peak:Float = 0;
			var frame = from;
			while (frame < to)
			{
				for (channel in 0...buffer.channels)
				{
					var index = frame * frameBytes + channel * bytesPerSample;
					var sample:Int = buffer.data[index];
					if (bytesPerSample == 2)
					{
						sample |= buffer.data[index + 1] << 8;
						if (sample >= 32768)
							sample -= 65536;
						peak = Math.max(peak, Math.abs(sample / 32768));
					}
					else
						peak = Math.max(peak, Math.abs((sample - 128) / 128));
				}
				frame += stride;
			}
			var halfWidth = Std.int(peak * 59);
			rect.setTo(60 - halfWidth, row, Math.max(1, halfWidth * 2), 1);
			pixels.fillRect(rect, 0xAA66CCFF);
		}
		dirty = true;
	}

	override public function destroy():Void
	{
		buffer = null;
		super.destroy();
	}
}
