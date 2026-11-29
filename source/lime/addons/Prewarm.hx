package lime.addons;

#if openfl
import openfl.Lib;
import openfl.display.BitmapData;
import openfl.events.Event;

class Prewarm
{
	public static var perFrame:Int = 8;

	static var queue:Array<BitmapData> = [];
	static var listening:Bool = false;

	public static function texture(bitmap:Null<BitmapData>):Bool
	{
		if (bitmap == null || bitmap.width <= 0 || bitmap.height <= 0) return false;
		var stage = Lib.current != null ? Lib.current.stage : null;
		if (stage == null || stage.context3D == null) return false;
		try
		{
			bitmap.getTexture(stage.context3D);
			return true;
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}

	public static function textures(bitmaps:Array<BitmapData>):Int
	{
		var count = 0;
		for (bitmap in bitmaps)
			if (texture(bitmap)) count++;
		return count;
	}

	public static function queueTextures(bitmaps:Array<BitmapData>):Void
	{
		for (bitmap in bitmaps)
			if (bitmap != null && queue.indexOf(bitmap) == -1) queue.push(bitmap);

		if (listening || queue.length == 0) return;
		var stage = Lib.current != null ? Lib.current.stage : null;
		if (stage == null) return;
		listening = true;
		stage.addEventListener(Event.ENTER_FRAME, onFrame);
	}

	public static function pending():Int
	{
		return queue.length;
	}

	static function onFrame(_:Event):Void
	{
		var amount = perFrame > 0 ? perFrame : 1;
		while (amount-- > 0 && queue.length > 0)
			texture(queue.shift());

		if (queue.length > 0) return;
		listening = false;
		var stage = Lib.current != null ? Lib.current.stage : null;
		if (stage != null) stage.removeEventListener(Event.ENTER_FRAME, onFrame);
	}
}
#end
