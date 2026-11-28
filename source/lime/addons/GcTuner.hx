package lime.addons;

#if cpp
import cpp.vm.Gc;
#end

class GcTuner
{
	public static var mode(default, null):GcMode = BALANCED;

	public static var balancedFreePercent:Int = 100;
	public static var balancedReserveMB:Int = #if mobile 4 #else 10 #end;
	public static var gameplayFreePercent:Int = #if mobile 100 #else 150 #end;
	public static var gameplayReserveMB:Int = #if mobile 32 #else 96 #end;
	public static var lowMemoryFreePercent:Int = 25;
	public static var lowMemoryReserveMB:Int = 4;

	public static function apply(value:GcMode, force:Bool = false):Void
	{
		if (value == mode && !force) return;
		mode = value;

		#if cpp
		switch (value)
		{
			case GAMEPLAY:
				Gc.setTargetFreeSpacePercentage(gameplayFreePercent);
				Gc.setMinimumFreeSpace(gameplayReserveMB * 1024 * 1024);
			case LOW_MEMORY:
				Gc.setTargetFreeSpacePercentage(lowMemoryFreePercent);
				Gc.setMinimumFreeSpace(lowMemoryReserveMB * 1024 * 1024);
			case LOADING, BALANCED:
				Gc.setTargetFreeSpacePercentage(balancedFreePercent);
				Gc.setMinimumFreeSpace(balancedReserveMB * 1024 * 1024);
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
