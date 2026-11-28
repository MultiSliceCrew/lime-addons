package lime.addons;

enum abstract GcMode(Int) from Int to Int
{
	var BALANCED = 0;
	var GAMEPLAY = 1;
	var LOADING = 2;
	var LOW_MEMORY = 3;
}
