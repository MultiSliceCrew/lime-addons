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
}
