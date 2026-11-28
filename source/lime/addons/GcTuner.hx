package lime.addons;

#if cpp
import cpp.vm.Gc;
#end

class GcTuner
{
	public static var mode(default, null):GcMode = BALANCED;

	public static var balancedFreePercent:Int = 50;
	public static var gameplayFreePercent:Int = 100;
	public static var gameplayReserveMB:Int = #if mobile 24 #else 64 #end;
	public static var lowMemoryFreePercent:Int = 20;

	public static function apply(value:GcMode):Void
	{
		if (value == mode) return;
		mode = value;

		#if cpp
		switch (value)
		{
			case GAMEPLAY:
				Gc.setTargetFreeSpacePercentage(gameplayFreePercent);
				Gc.setMinimumFreeSpace(gameplayReserveMB * 1024 * 1024);
			case LOW_MEMORY:
				Gc.setTargetFreeSpacePercentage(lowMemoryFreePercent);
				Gc.setMinimumFreeSpace(0);
			case LOADING, BALANCED:
				Gc.setTargetFreeSpacePercentage(balancedFreePercent);
				Gc.setMinimumFreeSpace(0);
		}
		#end
	}

	public static function enterGameplay():Void
	{
		apply(GAMEPLAY);
	}

	public static function enterLoading():Void
	{
		apply(LOADING);
	}

	public static function finishLoading(major:Bool = true, compact:Bool = false):Void
	{
		apply(BALANCED);
		collect(major, compact);
	}

	public static function leaveGameplay(collectNow:Bool = false):Void
	{
		apply(BALANCED);
		if (collectNow) collect(false);
	}

	public static function lowMemory():Void
	{
		apply(LOW_MEMORY);
		collect(true, true);
	}

	public static function collect(major:Bool = false, compact:Bool = false):Void
	{
		#if cpp
		Gc.run(major);
		if (compact) Gc.compact();
		#elseif hl
		hl.Gc.major();
		#end
	}
}
