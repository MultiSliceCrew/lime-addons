package lime.addons;

#if cpp
import cpp.vm.Gc;
#end

class Memory
{
	public static function used():Float
	{
		#if cpp
		return Gc.memInfo64(Gc.MEM_INFO_USAGE);
		#elseif hl
		return hl.Gc.stats().currentMemory;
		#else
		return 0;
		#end
	}

	public static function reserved():Float
	{
		#if cpp
		return Gc.memInfo64(Gc.MEM_INFO_RESERVED);
		#elseif hl
		return hl.Gc.stats().totalAllocated;
		#else
		return 0;
		#end
	}

	public static function format(bytes:Float, decimals:Int = 2):String
	{
		var units = ["B", "KB", "MB", "GB", "TB"];
		var index = 0;
		while (bytes >= 1024 && index < units.length - 1)
		{
			bytes /= 1024;
			index++;
		}
		var scale = Math.pow(10, index == 0 ? 0 : decimals);
		return '${Math.round(bytes * scale) / scale} ${units[index]}';
	}

	public static var peak(default, null):Float = 0;

	static var watchers:Array<{limit:Float, callback:Float->Void, fired:Bool}> = [];
	static var watching:Bool = false;

	public static function sample():Float
	{
		var current = used();
		if (current > peak) peak = current;
		return current;
	}

	public static function resetPeak():Void
	{
		peak = used();
	}

	public static function megabytes(bytes:Float):Float
	{
		return Math.round(bytes / 1048576 * 10) / 10;
	}

	public static function watch(limitBytes:Float, callback:Float->Void):Void
	{
		watchers.push({limit: limitBytes, callback: callback, fired: false});
		if (watching) return;

		#if lime
		var app = lime.app.Application.current;
		if (app != null)
		{
			watching = true;
			app.onUpdate.add(_ -> check());
		}
		#end
	}

	public static function unwatch(callback:Float->Void):Void
	{
		watchers = watchers.filter(watcher -> watcher.callback != callback);
	}

	public static function check():Void
	{
		if (watchers.length == 0) return;
		var current = sample();

		for (watcher in watchers)
		{
			if (current >= watcher.limit)
			{
				if (!watcher.fired)
				{
					watcher.fired = true;
					watcher.callback(current);
				}
			}
			else if (current < watcher.limit * 0.9)
			{
				watcher.fired = false;
			}
		}
	}
}
