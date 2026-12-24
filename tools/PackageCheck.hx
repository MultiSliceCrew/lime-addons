import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;

using StringTools;

class PackageCheck
{
	static final SYSTEM:Array<String> = [
		"libEGL.so", "libGLESv1_CM.so", "libGLESv2.so", "libGLESv3.so", "libOpenMAXAL.so", "libOpenSLES.so", "libaaudio.so", "libamidi.so", "libandroid.so",
		"libbinder_ndk.so", "libc.so", "libcamera2ndk.so", "libdl.so", "libft2.so", "libicu.so", "libjnigraphics.so", "liblog.so", "libm.so", "libmediandk.so",
		"libnativehelper.so", "libnativewindow.so", "libneuralnetworks.so", "libnfc-nci.so", "libstdc++.so", "libsync.so", "libvulkan.so", "libz.so"
	];

	static final MACHINES:Map<String, Int> = ["arm64-v8a" => 183, "armeabi-v7a" => 40, "x86_64" => 62, "x86" => 3];

	var zip:ZipIndex;
	var errors:Array<String> = [];
	var warnings:Array<String> = [];
	var notes:Array<String> = [];

	public function new(path:String)
	{
		zip = new ZipIndex(path);
	}

	public function run():Bool
	{
		var libraries = new Map<String, Array<ZipIndex.ZipItem>>();
		var pattern = ~/(^|\/)lib\/([^\/]+)\/([^\/]+\.so)$/;
		for (item in zip.items)
		{
			if (!pattern.match(item.path)) continue;
			var abi = pattern.matched(2);
			if (!libraries.exists(abi)) libraries.set(abi, []);
			libraries.get(abi).push(item);
		}

		var minSdk = readMinSdk();
		if (minSdk > 0) notes.push('Minimum Android version: API $minSdk');
		if (!Lambda.exists(zip.items, item -> item.path.endsWith("classes.dex"))) errors.push("There is no classes.dex, so the application has no Java code");
		if (!zip.signed && !Lambda.exists(zip.items, item -> ~/^META-INF\/.*\.(RSA|DSA|EC)$/.match(item.path)))
			warnings.push("The package is not signed, Android refuses to install it");
		if (!libraries.keys().hasNext()) warnings.push("There are no native libraries");

		compare(libraries);
		for (abi => items in libraries)
			checkLibraries(abi, items, minSdk);
		zip.close();

		for (line in notes)
			Sys.println(line);
		for (line in warnings)
			Sys.println('Warning: $line');
		for (line in errors)
			Sys.println('Error: $line');
		if (Sys.getEnv("GITHUB_ACTIONS") != null)
			for (line in errors)
				Sys.println('::error title=Package check::$line');
		Sys.println(errors.length > 0 ? '${errors.length} problems found' : "No problems found");
		return errors.length == 0;
	}

	function compare(libraries:Map<String, Array<ZipIndex.ZipItem>>):Void
	{
		var names = new Map<String, Bool>();
		for (items in libraries)
			for (item in items)
				names.set(Path.withoutDirectory(item.path), true);
		for (abi => items in libraries)
		{
			var own = [for (item in items) Path.withoutDirectory(item.path)];
			var missing = [for (name in names.keys()) if (own.indexOf(name) == -1) name];
			if (missing.length > 0) errors.push('$abi has no ${missing.join(", ")}, which other processors have');
		}
	}

	function checkLibraries(abi:String, items:Array<ZipIndex.ZipItem>, minSdk:Int):Void
	{
		var files = new Map<String, ElfFile>();
		var temp = Path.join([Sys.getEnv("TMPDIR") ?? Sys.getEnv("TEMP") ?? "/tmp", 'lime-addons-${Std.int(Date.now().getTime() / 1000)}-${Std.random(100000)}.so']);
		var compressed = 0;
		for (item in items)
		{
			var name = Path.withoutDirectory(item.path);
			if (!item.stored) compressed++;
			else if (zip.dataOffset(item) % 4096 != 0) errors.push('$abi/$name is not aligned to 4 KB inside the package, run zipalign');
			else if (zip.dataOffset(item) % 16384 != 0) warnings.push('$abi/$name is not aligned to 16 KB inside the package, run zipalign -P 16');
			try
			{
				zip.extract(item, temp);
				files.set(name, new ElfFile(temp));
			}
			catch (e:Dynamic)
			{
				errors.push('$abi/$name could not be read: $e');
			}
		}
		if (FileSystem.exists(temp)) FileSystem.deleteFile(temp);
		notes.push('$abi: ${items.length} libraries, ${compressed == 0 ? "stored" : (compressed == items.length ? "compressed" : '$compressed compressed')}');

		for (name => file in files)
		{
			var label = '$abi/$name';
			var machine = MACHINES.get(abi);
			if (machine != null && file.machine != machine) errors.push('$label was built for another processor');
			if (file.is64 && file.pageAlignment < 16384) errors.push('$label is aligned to ${Std.int(file.pageAlignment / 1024)} KB pages, Android 15 devices with 16 KB pages cannot open it');
			if (file.textRelocations) errors.push('$label has text relocations, Android refuses to load it');
			if (file.relr > 0 && minSdk > 0 && minSdk < file.relr) errors.push('$label uses RELR relocations, which need API ${file.relr}, but the package accepts API $minSdk');
			if (file.packedRelocations && minSdk > 0 && minSdk < 23) errors.push('$label uses packed relocations, which need API 23');
			for (library in file.needed)
				if (!files.exists(library) && SYSTEM.indexOf(library) == -1) errors.push('$label needs $library, which is not in the package');

			var missing = [];
			for (symbol in file.undefined)
			{
				if (!symbol.startsWith("_ZNSt6__ndk1") && !symbol.startsWith("_ZNKSt6__ndk1") && !symbol.startsWith("_ZTVNSt6__ndk1") && !symbol.startsWith("_ZTINSt6__ndk1")) continue;
				var found = false;
				for (library in file.needed)
				{
					var other = files.get(library);
					if (other != null && other.defined.exists(symbol)) found = true;
				}
				if (!found) missing.push(symbol);
			}
			if (missing.length > 0) errors.push('$label needs ${missing.length} C++ functions that its libraries do not have, such as ${missing[0]}');
		}
	}

	function readMinSdk():Int
	{
		var item = zip.find("AndroidManifest.xml");
		if (item == null) return 0;
		try
		{
			return attribute(zip.read(item), 0x0101020c);
		}
		catch (e:Dynamic)
		{
			return 0;
		}
	}

	static function attribute(xml:Bytes, id:Int):Int
	{
		var resources:Array<Int> = [];
		var position = 8;
		while (position + 8 <= xml.length)
		{
			var type = xml.getUInt16(position);
			var headerSize = xml.getUInt16(position + 2);
			var size = xml.getInt32(position + 4);
			if (size <= 0) break;
			if (type == 0x0180)
			{
				for (i in 0...Std.int((size - headerSize) / 4))
					resources.push(xml.getInt32(position + headerSize + i * 4));
			}
			else if (type == 0x0102)
			{
				var body = position + headerSize;
				var start = body + xml.getUInt16(body + 8);
				var step = xml.getUInt16(body + 10);
				for (i in 0...xml.getUInt16(body + 12))
				{
					var at = start + i * step;
					var name = xml.getInt32(at + 4);
					if (name >= 0 && name < resources.length && resources[name] == id) return xml.getInt32(at + 16);
				}
			}
			position += size;
		}
		return 0;
	}
}
