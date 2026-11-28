import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.io.Process;

using StringTools;

typedef CacheFile =
{
	path:String,
	size:Float,
	time:Float
}

class Run
{
	static var windows:Bool = Sys.systemName() == "Windows";

	public static function main():Void
	{
		var args = Sys.args();

		if (Sys.getEnv("HAXELIB_RUN") == "1" && args.length > 0)
		{
			var cwd = args.pop();
			if (FileSystem.exists(cwd)) Sys.setCwd(cwd);
		}

		var command = args.length > 0 ? args.shift() : "help";

		switch (command)
		{
			case "cache":
				cache(args);
			case "env":
				env(args);
			case "doctor":
				doctor();
			case "version":
				Sys.println("1.0.0");
			default:
				help();
		}
	}

	static function help():Void
	{
		Sys.println("lime-addons 1.0.0");
		Sys.println("");
		Sys.println("Usage: haxelib run lime-addons <command>");
		Sys.println("");
		Sys.println("  cache path                    Show the compile cache folder");
		Sys.println("  cache info [--cache dir]      Show the size of the compile cache");
		Sys.println("  cache clear [--cache dir]     Delete every cached object");
		Sys.println("  cache trim <mb> [--cache dir] Delete the oldest objects until the cache fits");
		Sys.println("  cache drop-pch [--cache dir]  Delete precompiled headers from the cache");
		Sys.println("  cache prune <dirs...> [--cache dir]");
		Sys.println("                                Keep only the objects linked by the builds in <dirs>");
		Sys.println("  env [--github]                Print the hxcpp variables for fast builds");
		Sys.println("  doctor                        Check the build setup");
	}

	static function option(args:Array<String>, name:String):Null<String>
	{
		var index = args.indexOf(name);
		if (index == -1 || index + 1 >= args.length) return null;
		var value = args[index + 1];
		args.splice(index, 2);
		return value;
	}

	static function home():Null<String>
	{
		for (name in ["HOME", "USERPROFILE"])
		{
			var value = Sys.getEnv(name);
			if (value != null && value != "") return Path.normalize(value);
		}
		return null;
	}

	static function cacheRoot(args:Array<String>):String
	{
		var path = option(args, "--cache");
		if (path == null) path = Sys.getEnv("HXCPP_COMPILE_CACHE");
		if (path == null || path == "")
		{
			var dir = home();
			path = dir == null ? ".hxcpp_cache" : Path.join([dir, ".hxcpp_cache"]);
		}
		return Path.removeTrailingSlashes(Path.normalize(path));
	}

	static function key(path:String):String
	{
		var value = Path.normalize(path.replace("\\", "/"));
		return windows ? value.toLowerCase() : value;
	}

	static function walk(dir:String, files:Array<CacheFile>):Void
	{
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return;
		for (name in FileSystem.readDirectory(dir))
		{
			var path = dir + "/" + name;
			if (FileSystem.isDirectory(path))
			{
				walk(path, files);
			}
			else
			{
				var stat = FileSystem.stat(path);
				files.push({path: path, size: stat.size, time: stat.mtime.getTime()});
			}
		}
	}

	static function removeEmpty(dir:String, root:Bool = true):Bool
	{
		if (!FileSystem.isDirectory(dir)) return false;
		var empty = true;
		for (name in FileSystem.readDirectory(dir))
		{
			var path = dir + "/" + name;
			if (FileSystem.isDirectory(path))
			{
				if (!removeEmpty(path, false)) empty = false;
			}
			else
			{
				empty = false;
			}
		}
		if (empty && !root)
		{
			try
			{
				FileSystem.deleteDirectory(dir);
			}
			catch (e:Dynamic)
			{
				return false;
			}
		}
		return empty;
	}

	static function remove(file:CacheFile):Bool
	{
		try
		{
			FileSystem.deleteFile(file.path);
			return true;
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}

	static function megabytes(bytes:Float):String
	{
		return Std.string(Math.round(bytes / 1024 / 1024 * 10) / 10) + " MB";
	}

	static function isPch(path:String):Bool
	{
		var lower = path.toLowerCase();
		return lower.endsWith(".pch") || lower.endsWith(".gch");
	}

	static function cache(args:Array<String>):Void
	{
		var action = args.length > 0 ? args.shift() : "info";
		var root = cacheRoot(args);

		switch (action)
		{
			case "path":
				Sys.println(root);
			case "info":
				var files = [];
				walk(root, files);
				var total = 0.0;
				var projects = new Map<String, Float>();
				for (file in files)
				{
					total += file.size;
					var rel = file.path.substr(root.length + 1);
					var project = rel.split("/")[0];
					projects.set(project, (projects.exists(project) ? projects.get(project) : 0) + file.size);
				}
				Sys.println('Cache: $root');
				Sys.println('Files: ${files.length}');
				Sys.println('Size: ${megabytes(total)}');
				var names = [for (name in projects.keys()) name];
				names.sort((a, b) -> projects.get(b) > projects.get(a) ? 1 : -1);
				for (name in names)
					Sys.println('  $name: ${megabytes(projects.get(name))}');
			case "clear":
				var files = [];
				walk(root, files);
				var removed = 0;
				for (file in files)
					if (remove(file)) removed++;
				removeEmpty(root);
				Sys.println('Removed $removed files');
			case "drop-pch":
				var files = [];
				walk(root, files);
				var removed = 0;
				for (file in files)
					if (isPch(file.path) && remove(file)) removed++;
				removeEmpty(root);
				Sys.println('Removed $removed precompiled headers');
			case "trim":
				var limit = args.length > 0 ? Std.parseFloat(args[0]) : Math.NaN;
				if (Math.isNaN(limit))
				{
					Sys.println("Expected a size in megabytes");
					Sys.exit(1);
				}
				trim(root, limit);
			case "prune":
				prune(root, args.length > 0 ? args : ["export"]);
			default:
				help();
				Sys.exit(1);
		}
	}

	static function trim(root:String, limitMB:Float):Void
	{
		var files = [];
		walk(root, files);
		var total = 0.0;
		for (file in files)
			total += file.size;
		var limit = limitMB * 1024 * 1024;
		files.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
		var removed = 0;
		for (file in files)
		{
			if (total <= limit) break;
			if (remove(file))
			{
				total -= file.size;
				removed++;
			}
		}
		removeEmpty(root);
		Sys.println('Removed $removed files, cache is now ${megabytes(total)}');
	}

	static function findLinkLists(dir:String, lists:Array<String>):Void
	{
		if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return;
		for (name in FileSystem.readDirectory(dir))
		{
			var path = dir + "/" + name;
			if (FileSystem.isDirectory(path))
				findLinkLists(path, lists);
			else if (name == "all_objs")
				lists.push(path);
		}
	}

	static function prune(root:String, dirs:Array<String>):Void
	{
		if (!FileSystem.exists(root))
		{
			Sys.println('No compile cache at $root');
			return;
		}

		var lists = [];
		for (dir in dirs)
			findLinkLists(Path.normalize(dir), lists);

		var rootKey = key(FileSystem.fullPath(root)) + "/";
		var used = new Map<String, Bool>();
		var projects = new Map<String, Bool>();

		for (list in lists)
		{
			for (line in File.getContent(list).split("\n"))
			{
				var entry = line.trim();
				if (entry.startsWith("\"") && entry.endsWith("\"") && entry.length > 1) entry = entry.substr(1, entry.length - 2);
				if (entry == "") continue;
				var path = key(entry);
				if (!path.startsWith(rootKey)) continue;
				var rel = path.substr(rootKey.length);
				used.set(rel, true);
				projects.set(rel.split("/")[0], true);
			}
		}

		var count = Lambda.count(used);
		if (count == 0)
		{
			Sys.println("No linked objects from the cache were found, nothing to prune");
			return;
		}

		var removed = 0;
		var freed = 0.0;
		var fullRoot = Path.removeTrailingSlashes(Path.normalize(FileSystem.fullPath(root)));

		for (project in projects.keys())
		{
			var files = [];
			walk(fullRoot + "/" + project, files);
			for (file in files)
			{
				var rel = key(file.path).substr(rootKey.length);
				if (used.exists(rel)) continue;
				if (rel.indexOf("/pch") != -1 && !isPch(file.path)) continue;
				if (remove(file))
				{
					removed++;
					freed += file.size;
				}
			}
		}

		removeEmpty(fullRoot);
		Sys.println('Linked objects: $count, removed $removed unused files (${megabytes(freed)})');
	}

	static function threads():Int
	{
		var value = Sys.getEnv("HXCPP_COMPILE_THREADS");
		if (value != null && Std.parseInt(value) != null) return Std.parseInt(value);
		value = Sys.getEnv("NUMBER_OF_PROCESSORS");
		if (value != null && Std.parseInt(value) != null) return Std.parseInt(value);
		for (command in [["nproc"], ["sysctl", "-n", "hw.ncpu"]])
		{
			var result = read(command[0], command.slice(1));
			if (result != null && Std.parseInt(result) != null) return Std.parseInt(result);
		}
		return 4;
	}

	static function read(command:String, args:Array<String>):Null<String>
	{
		try
		{
			var process = new Process(command, args);
			var output = process.stdout.readAll().toString().trim();
			var code = process.exitCode();
			process.close();
			return code == 0 ? output : null;
		}
		catch (e:Dynamic)
		{
			return null;
		}
	}

	static function env(args:Array<String>):Void
	{
		var github = args.remove("--github");
		var root = cacheRoot(args);
		var size = Sys.getEnv("HXCPP_CACHE_MB");
		var values = [
			"HXCPP_COMPILE_CACHE" => root,
			"HXCPP_COMPILE_THREADS" => Std.string(threads()),
			"HXCPP_CACHE_MB" => (size == null || size == "") ? "4096" : size
		];

		if (!FileSystem.exists(root)) FileSystem.createDirectory(root);

		var file = Sys.getEnv("GITHUB_ENV");
		if (github && file != null && file != "")
		{
			var output = File.append(file, false);
			for (name => value in values)
				output.writeString('$name=$value\n');
			output.close();
			for (name => value in values)
				Sys.println('$name=$value');
			return;
		}

		for (name => value in values)
			Sys.println(windows ? 'set $name=$value' : 'export $name="$value"');
	}

	static function doctor():Void
	{
		Sys.println("lime-addons 1.0.0");
		Sys.println('Host: ${Sys.systemName()}');
		var haxe = read("haxe", ["--version"]);
		Sys.println('Haxe: ${haxe == null ? "not found" : haxe}');
		for (lib in ["lime", "hxcpp", "openfl", "flixel"])
		{
			var path = read("haxelib", ["libpath", lib]);
			Sys.println('$lib: ${path == null || path == "" ? "not installed" : path}');
		}
		var root = cacheRoot([]);
		var cacheEnv = Sys.getEnv("HXCPP_COMPILE_CACHE");
		Sys.println('Compile cache: $root${cacheEnv == null || cacheEnv == "" ? " (default)" : ""}');
		Sys.println('Compile threads: ${threads()}');
		for (name in ["ANDROID_SDK_ROOT", "ANDROID_HOME", "ANDROID_NDK_ROOT", "JAVA_HOME"])
		{
			var value = Sys.getEnv(name);
			if (value != null && value != "") Sys.println('$name: $value');
		}
	}
}
