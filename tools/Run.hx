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
	static inline var VERSION:String = "1.6.0";

	static var library:String = Sys.getCwd();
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
			case "assets":
				assets(args);
			case "size":
				size(args);
			case "check":
				check(args);
			case "start-test":
				startTest(args);
			case "version":
				Sys.println(VERSION);
			default:
				help();
		}
	}

	static function help():Void
	{
		Sys.println('lime-addons $VERSION');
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
		Sys.println("  assets [dir] [--top n] [--duplicates] [--max-size px]");
		Sys.println("                                Report asset sizes, big images and duplicate files");
		Sys.println("  size <apk|ipa|aab|zip|dir> [--top n] [--depth n]");
		Sys.println("                                Show what takes space in a build package or folder");
		Sys.println("  check <apk|aab>               Find problems that keep a package from installing or opening");
		Sys.println("  start-test <apk> [--seconds n] [--frames n] [--log file]");
		Sys.println("                                Open a package on a simulated Android (Linux)");
	}

	static function check(args:Array<String>):Void
	{
		if (args.length == 0 || !FileSystem.exists(args[0]))
		{
			Sys.println("Usage: haxelib run lime-addons check <apk|aab>");
			Sys.exit(1);
		}
		try
		{
			if (!new PackageCheck(args[0]).run()) Sys.exit(1);
		}
		catch (e:Dynamic)
		{
			Sys.println('Could not read ${args[0]}: $e');
			Sys.exit(1);
		}
	}

	static function startTest(args:Array<String>):Void
	{
		var script = Path.join([library, "android-sim", "start-test.sh"]);
		if (!FileSystem.exists(script))
		{
			Sys.println('Could not find $script');
			Sys.exit(1);
		}
		Sys.exit(Sys.command("bash", [script].concat(args)));
	}

	static function size(args:Array<String>):Void
	{
		var top = Std.parseInt(option(args, "--top") ?? "15");
		var depth = Std.parseInt(option(args, "--depth") ?? "2");
		if (args.length == 0)
		{
			Sys.println("Usage: haxelib run lime-addons size <apk|ipa|aab|zip|dir> [--top n] [--depth n]");
			Sys.exit(1);
		}
		var target = Path.normalize(args[0]);
		if (!FileSystem.exists(target))
		{
			Sys.println('Nothing at $target');
			Sys.exit(1);
		}
		var entries:Array<{path:String, size:Float, packed:Float}> = [];
		if (FileSystem.isDirectory(target))
		{
			var files:Array<CacheFile> = [];
			walk(target, files);
			for (file in files)
				entries.push({path: file.path.substr(target.length + 1).replace("\\", "/"), size: file.size, packed: file.size});
		}
		else
		{
			try
			{
				var zip = new ZipIndex(target);
				for (item in zip.items)
					if (!item.path.endsWith("/")) entries.push({path: item.path, size: item.size, packed: item.packed});
				zip.close();
			}
			catch (e:Dynamic)
			{
				Sys.println('Could not read $target as a zip package: $e');
				Sys.exit(1);
			}
		}
		var total = 0.0;
		var packed = 0.0;
		var groups = new Map<String, {size:Float, packed:Float, count:Int}>();
		for (entry in entries)
		{
			total += entry.size;
			packed += entry.packed;
			var parts = entry.path.split("/");
			var key = parts.slice(0, Std.int(Math.min(depth, parts.length - 1))).join("/");
			if (key == "") key = "(root)";
			var group = groups.get(key);
			if (group == null)
			{
				group = {size: 0, packed: 0, count: 0};
				groups.set(key, group);
			}
			group.size += entry.size;
			group.packed += entry.packed;
			group.count++;
		}
		Sys.println('$target: ${entries.length} files, ${megabytes(total)} unpacked, ${megabytes(packed)} stored');
		Sys.println("");
		var keys = [for (key in groups.keys()) key];
		keys.sort((a, b) -> Reflect.compare(groups.get(b).packed, groups.get(a).packed));
		for (key in keys)
		{
			var group = groups.get(key);
			var share = packed > 0 ? Math.round(group.packed / packed * 1000) / 10 : 0;
			Sys.println('  ${megabytes(group.packed).lpad(" ", 10)}  ${Std.string(share).lpad(" ", 5)}%  ${Std.string(group.count).lpad(" ", 6)} files  $key');
		}
		Sys.println("");
		Sys.println('Biggest files:');
		entries.sort((a, b) -> Reflect.compare(b.packed, a.packed));
		for (i in 0...Std.int(Math.min(top, entries.length)))
		{
			var entry = entries[i];
			var ratio = entry.size > 0 ? Math.round(entry.packed / entry.size * 100) : 100;
			Sys.println('  ${megabytes(entry.packed).lpad(" ", 10)}  ${Std.string(ratio).lpad(" ", 3)}% of ${megabytes(entry.size)}  ${entry.path}');
		}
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
		if (bytes < 1024 * 1024) return Std.string(Math.round(bytes / 1024 * 10) / 10) + " KB";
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
				if (rel.indexOf("/pch") != -1)
				{
					var object = Path.withoutExtension(rel) + ".obj";
					if (used.exists(object)) continue;
					if (!isPch(file.path) && !FileSystem.exists(Path.withoutExtension(file.path) + ".obj")) continue;
				}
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
		Sys.println('lime-addons $VERSION');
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

	static function assets(args:Array<String>):Void
	{
		var top = Std.parseInt(option(args, "--top") ?? "15");
		var maxSize = Std.parseInt(option(args, "--max-size") ?? "4096");
		var duplicates = args.remove("--duplicates");
		var root = Path.normalize(args.length > 0 ? args[0] : "assets");
		if (!FileSystem.exists(root) || !FileSystem.isDirectory(root))
		{
			Sys.println('No folder at $root');
			Sys.exit(1);
		}

		var files:Array<CacheFile> = [];
		walk(root, files);
		var total = 0.0;
		var byExtension = new Map<String, {count:Int, size:Float}>();
		for (file in files)
		{
			total += file.size;
			var extension = Path.extension(file.path).toLowerCase();
			if (extension == "") extension = "(none)";
			var entry = byExtension.get(extension);
			if (entry == null)
			{
				entry = {count: 0, size: 0};
				byExtension.set(extension, entry);
			}
			entry.count++;
			entry.size += file.size;
		}

		Sys.println('Assets: $root');
		Sys.println('Files: ${files.length}');
		Sys.println('Size: ${megabytes(total)}');
		Sys.println("");
		Sys.println("By type:");
		var extensions = [for (name in byExtension.keys()) name];
		extensions.sort((a, b) -> byExtension.get(b).size > byExtension.get(a).size ? 1 : -1);
		for (name in extensions)
		{
			var entry = byExtension.get(name);
			Sys.println('  .$name: ${entry.count} files, ${megabytes(entry.size)}');
		}

		Sys.println("");
		Sys.println('Biggest files:');
		files.sort((a, b) -> b.size > a.size ? 1 : (b.size < a.size ? -1 : 0));
		for (index in 0...Std.int(Math.min(top ?? 15, files.length)))
			Sys.println('  ${megabytes(files[index].size)}  ${files[index].path.substr(root.length + 1)}');

		var big = [];
		for (file in files)
		{
			if (!file.path.toLowerCase().endsWith(".png")) continue;
			var size = pngSize(file.path);
			if (size != null && (size.width > (maxSize ?? 4096) || size.height > (maxSize ?? 4096)))
				big.push('  ${size.width}x${size.height}  ${file.path.substr(root.length + 1)}');
		}
		if (big.length > 0)
		{
			Sys.println("");
			Sys.println('Images bigger than ${maxSize}px (some phones cannot load them as one texture):');
			for (line in big)
				Sys.println(line);
		}

		if (duplicates)
		{
			var bySize = new Map<String, Array<String>>();
			for (file in files)
			{
				if (file.size <= 0) continue;
				var key = Std.string(file.size);
				if (!bySize.exists(key)) bySize.set(key, []);
				bySize.get(key).push(file.path);
			}
			var groups = [];
			var wasted = 0.0;
			for (key => paths in bySize)
			{
				if (paths.length < 2) continue;
				var byHash = new Map<String, Array<String>>();
				for (path in paths)
				{
					var hash = haxe.crypto.Md5.make(File.getBytes(path)).toHex();
					if (!byHash.exists(hash)) byHash.set(hash, []);
					byHash.get(hash).push(path);
				}
				for (same in byHash)
				{
					if (same.length < 2) continue;
					groups.push(same);
					wasted += Std.parseFloat(key) * (same.length - 1);
				}
			}
			Sys.println("");
			if (groups.length == 0)
			{
				Sys.println("No duplicate files");
			}
			else
			{
				Sys.println('Duplicate files (${megabytes(wasted)} could be saved):');
				for (same in groups)
				{
					Sys.println('  ${same[0].substr(root.length + 1)}');
					for (index in 1...same.length)
						Sys.println('    = ${same[index].substr(root.length + 1)}');
				}
			}
		}
	}

	static function pngSize(path:String):Null<{width:Int, height:Int}>
	{
		try
		{
			var input = File.read(path, true);
			var header = input.read(24);
			input.close();
			if (header.length < 24 || header.get(1) != 0x50 || header.get(2) != 0x4E || header.get(3) != 0x47) return null;
			var width = (header.get(16) << 24) | (header.get(17) << 16) | (header.get(18) << 8) | header.get(19);
			var height = (header.get(20) << 24) | (header.get(21) << 16) | (header.get(22) << 8) | header.get(23);
			return {width: width, height: height};
		}
		catch (e:Dynamic)
		{
			return null;
		}
	}
}
