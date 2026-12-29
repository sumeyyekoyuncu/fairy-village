extends StaticBody3D
## Çiçek saplı ışık feneri: kıvrılarak eğilen bir sap, ucunda çan çiçeği
## biçiminde bir şapka ve altında sarkan parlak ampul. Dibinde yapraklar ve çiçekler.

## Ampulün yeri; sahnedeki ışık da burada durur.
const BULB := Vector3(0.85, 2.65, 0)


func _ready() -> void:
	var stem := MeshKit.toon(Color(0.42, 0.65, 0.38), 0.2)
	var shade := MeshKit.toon(Color(0.66, 0.46, 0.98), 0.2)
	var shade_tip := MeshKit.toon(Color(0.8, 0.62, 1.0), 0.2)
	var leaf := MeshKit.toon(Color(0.5, 0.78, 0.45), 0.35)
	var parts := []

	# Sap: dik yükselir, tepede çoban asası gibi kıvrılır.
	var points := [Vector3(0, 0, 0), Vector3(0.04, 1.2, 0), Vector3(0.08, 2.3, 0),
		Vector3(0.3, 3.0, 0), Vector3(0.65, 3.2, 0), Vector3(0.85, 3.1, 0)]
	parts.append_array(MeshKit.stalk(points, 0.11, 0.05, stem))

	# Çan çiçeği şapka: aşağı bakan geniş koni + kenarında yuvarlak uçlar.
	var shade_center := BULB + Vector3(0, 0.22, 0)
	parts.append(MeshKit.tube(Vector3(0.85, 3.1, 0), shade_center + Vector3(0, 0.15, 0), 0.03, 0.03, stem, 6))
	parts.append(MeshKit.part(MeshKit.cylinder(0.25, 14), shade, shade_center, Vector3(0.62, 0.32, 0.62)))
	for i in 6:
		var angle := TAU * i / 6
		var tip := shade_center + Vector3(cos(angle) * 0.3, -0.17, sin(angle) * 0.3)
		parts.append(MeshKit.part(MeshKit.sphere(0), shade_tip, tip, Vector3(0.12, 0.08, 0.12)))
	parts.append(MeshKit.part(MeshKit.sphere(1), MeshKit.glow(Color(2.4, 2.0, 1.1)), BULB, Vector3.ONE * 0.3))

	# Dipte yapraklar ve küçük çiçekler.
	for i in 4:
		var angle := TAU * i / 4 + 0.4
		var dir := Vector3(cos(angle), 0, sin(angle))
		parts.append(MeshKit.part(MeshKit.sphere(1), leaf, dir * 0.28 + Vector3(0, 0.08, 0),
			Vector3(0.5, 0.06, 0.2), Vector3(0, -angle, 0.35)))
	var petal := MeshKit.toon(Color(1.0, 0.85, 0.4), 0.3)
	var middle := MeshKit.toon(Color(1.0, 0.6, 0.4))
	for i in 3:
		var angle := TAU * i / 3
		var pos := Vector3(cos(angle), 0, sin(angle)) * 0.4
		parts.append_array(MeshKit.moved(MeshKit.flower("daisy", petal, middle, stem, 0.3),
			Transform3D(Basis(Vector3.UP, angle), pos)))

	$Model.add_child(MeshKit.instance(parts))
	# Işık ampulün biraz altında; şapkayı beyaza boğmasın.
	$Model/Light.position = BULB - Vector3(0, 0.45, 0)
