package lime.addons;

import haxe.Timer;

/**
 * Runs queued work on the main thread a little at a time, so long jobs do not freeze a frame.
 */
class FrameBudget
{
	/**
	 * How many milliseconds of queued work can run in each frame.
	 */
	public static var budgetMs:Float = 4;

	public static var pending(get, never):Int;

	/**
	 * Called once the queue becomes empty.
	 */
	public static var onIdle:Null<Void->Void> = null;

	static var queue:Array<Void->Bool> = [];
	static var listener:Null<Float->Void> = null;

	/**
	 * Adds a task that runs once.
	 */
	public static function add(task:Void->Void):Void
	{
		if (task == null) return;
		queue.push(function():Bool
		{
			task();
			return true;
		});
		listen();
	}

	/**
	 * Adds a task that runs every frame until it returns `true`.
	 */
	public static function addStep(step:Void->Bool):Void
	{
		if (step == null) return;
		queue.push(step);
		listen();
	}

	/**
	 * Runs a function on every item of a list, spread over frames.
	 */
	public static function each<T>(items:Array<T>, work:T->Void, ?done:Void->Void):Void
	{
		var index = 0;
		var list = items == null ? [] : items.copy();
		addStep(function():Bool
		{
			if (index < list.length) work(list[index++]);
			if (index < list.length) return false;
			if (done != null) done();
			return true;
		});
	}

	/**
	 * Runs everything left in the queue now.
	 */
	public static function flush():Void
	{
		while (queue.length > 0)
		{
			var task = queue[0];
			if (runTask(task)) queue.shift();
		}
		finish();
	}

	public static function clear():Void
	{
		queue = [];
		finish();
	}

	static function get_pending():Int
	{
		return queue.length;
	}

	static function runTask(task:Void->Bool):Bool
	{
		try
		{
			return task();
		}
		catch (e:Dynamic)
		{
			return true;
		}
	}

	static function tick():Void
	{
		var started = Timer.stamp();
		var limit = (budgetMs > 0 ? budgetMs : 1) / 1000;
		while (queue.length > 0)
		{
			var task = queue[0];
			if (runTask(task)) queue.shift();
			if (Timer.stamp() - started >= limit) break;
		}
		if (queue.length == 0) finish();
	}

	static function listen():Void
	{
		#if lime
		if (listener != null) return;
		var app = lime.app.Application.current;
		if (app == null)
		{
			flush();
			return;
		}
		listener = function(_:Float):Void tick();
		app.onUpdate.add(listener);
		#else
		flush();
		#end
	}

	static function finish():Void
	{
		#if lime
		var app = lime.app.Application.current;
		if (listener != null && app != null) app.onUpdate.remove(listener);
		#end
		var wasListening = listener != null;
		listener = null;
		if (wasListening && onIdle != null) onIdle();
	}
}
