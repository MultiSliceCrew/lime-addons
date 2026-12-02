package lime.addons;

/**
 * Runs work on a background thread and gets the result back on the main thread.
 * Falls back to running on the main thread where threads are not available.
 */
class Jobs
{
	/**
	 * How many background threads can run at the same time.
	 */
	public static var maxThreads(default, set):Int = 2;

	public static var running(default, null):Int = 0;

	#if (lime && target.threaded)
	static var pool:Null<lime.system.ThreadPool> = null;
	static var nextId:Int = 0;
	static var callbacks:Map<Int, {done:Null<Dynamic->Void>, error:Null<String->Void>}> = [];
	#end

	/**
	 * Runs `work` in the background.
	 *
	 * @param work The work to do. It must not touch the display or other main thread objects.
	 * @param done Called on the main thread with the result.
	 * @param error Called on the main thread when the work throws.
	 */
	public static function run<T>(work:Void->T, ?done:T->Void, ?error:String->Void):Void
	{
		if (work == null) return;
		#if (lime && target.threaded)
		var id = nextId++;
		callbacks.set(id, {done: cast done, error: error});
		running++;
		getPool().run(function(state:Dynamic, output:lime.system.WorkOutput):Void
		{
			try
			{
				output.sendComplete({id: id, value: work()});
			}
			catch (e:Dynamic)
			{
				output.sendError({id: id, message: Std.string(e)});
			}
		}, null);
		#else
		var result:Null<T> = null;
		try
		{
			result = work();
		}
		catch (e:Dynamic)
		{
			if (error != null) error(Std.string(e));
			return;
		}
		if (done != null) done(result);
		#end
	}

	/**
	 * Runs many jobs and calls `done` with every result once they all finish.
	 * Results keep the order of `works`, and failed jobs give `null`.
	 */
	public static function all<T>(works:Array<Void->T>, done:Array<Null<T>>->Void):Void
	{
		var results:Array<Null<T>> = [for (_ in works) null];
		var left = works.length;
		if (left == 0)
		{
			if (done != null) done(results);
			return;
		}
		for (index in 0...works.length)
		{
			run(works[index], function(value:T):Void
			{
				results[index] = value;
				if (--left == 0 && done != null) done(results);
			}, function(_:String):Void
			{
				if (--left == 0 && done != null) done(results);
			});
		}
	}

	static function set_maxThreads(value:Int):Int
	{
		maxThreads = value < 1 ? 1 : value;
		#if (lime && target.threaded)
		if (pool != null) pool.maxThreads = maxThreads;
		#end
		return maxThreads;
	}

	#if (lime && target.threaded)
	static function getPool():lime.system.ThreadPool
	{
		if (pool != null) return pool;
		var created = new lime.system.ThreadPool(0, maxThreads);
		created.onComplete.add(function(message:Dynamic):Void finishJob(message.id, message.value, null));
		created.onError.add(function(message:Dynamic):Void finishJob(message.id, null, message.message));
		pool = created;
		return created;
	}

	static function finishJob(id:Int, value:Dynamic, message:Null<String>):Void
	{
		running--;
		var entry = callbacks.get(id);
		callbacks.remove(id);
		if (entry == null) return;
		if (message != null)
		{
			if (entry.error != null) entry.error(message);
		}
		else if (entry.done != null)
		{
			entry.done(value);
		}
	}
	#end
}
