## Unit tests for `HostFinder` (1-tap Nearby + LAN deduplication) and `NearbyMatchTransport`
## desktop no-op / endpoint-name splitting (T-009).
extends TestCase


func test_host_finder_deduplicates_nearby_and_lan_by_instance_id() -> void:
	var finder := HostFinder.new()
	finder.add_nearby("ep_1", "CarWars P1", "abcd1234")
	assert_eq(finder.list().size(), 1, "one nearby host")
	assert_eq(HostFinder.badge_for(finder.list()[0]), "Nearby", "Nearby badge")

	finder.add_lan("192.168.1.42", "CarWars P1", "abcd1234", 47778)
	assert_eq(finder.list().size(), 1, "deduplicated into one row")
	assert_eq(HostFinder.badge_for(finder.list()[0]), "Nearby · Wi-Fi", "merged badge")

	finder.remove_nearby("ep_1")
	assert_eq(finder.list().size(), 1, "still visible on Wi-Fi")
	assert_eq(HostFinder.badge_for(finder.list()[0]), "Wi-Fi", "Wi-Fi badge")

	finder.remove_lan("abcd1234")
	assert_eq(finder.list().size(), 0, "removed when both lost")


func test_nearby_split_endpoint_name_and_desktop_noop() -> void:
	var parts: Dictionary = NearbyMatchTransport.split_endpoint_name("CarWars P1|deadbeef")
	assert_eq(str(parts["name"]), "CarWars P1", "host name")
	assert_eq(str(parts["id"]), "deadbeef", "instance id")

	var n := NearbyMatchTransport.new()
	assert_false(n.start_advertising("P1", "1"), "no-op on desktop")
	assert_false(n.start_scanning(), "no-op on desktop")
	assert_false(n.is_connected_peer(), "not connected")
	n.close()
