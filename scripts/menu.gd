extends Control

@onready var titulo: Label = $ContenedorCentrado/Contenido/Titulo
@onready var panel_principal: VBoxContainer = $ContenedorCentrado/Contenido/PanelPrincipal
@onready var panel_niveles: VBoxContainer = $ContenedorCentrado/Contenido/PanelNiveles
@onready var panel_ajustes: VBoxContainer = $ContenedorCentrado/Contenido/PanelAjustes
@onready var etiqueta_volumen: Label = $ContenedorCentrado/Contenido/PanelAjustes/EtiquetaVolumen
@onready var control_volumen: HSlider = $ContenedorCentrado/Contenido/PanelAjustes/ControlVolumen
@onready var modo_pantalla: OptionButton = $ContenedorCentrado/Contenido/PanelAjustes/ModoPantalla
var parpadeo := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	EfectosSonido.start_ambient(-10.0)

	_estilizar_botones()
	$ContenedorCentrado/Contenido/PanelPrincipal/BotonJugar.pressed.connect(_iniciar)
	$ContenedorCentrado/Contenido/PanelPrincipal/BotonNiveles.pressed.connect(func(): _mostrar("niveles"))
	$ContenedorCentrado/Contenido/PanelPrincipal/BotonAjustes.pressed.connect(func(): _mostrar("ajustes"))
	$ContenedorCentrado/Contenido/PanelPrincipal/BotonSalir.pressed.connect(func(): get_tree().quit())

	for i in range(5):
		var boton: Button = panel_niveles.get_node("Nivel%d" % (i + 1))
		boton.pressed.connect(func(nivel: int = i + 1): Globales.new_game(nivel))

	$ContenedorCentrado/Contenido/PanelNiveles/VolverNiveles.pressed.connect(func(): _mostrar("principal"))
	$ContenedorCentrado/Contenido/PanelAjustes/VolverAjustes.pressed.connect(func(): _mostrar("principal"))

	control_volumen.value = Globales.volume
	modo_pantalla.select(Globales.window_mode)
	_actualizar_volumen(Globales.volume)
	control_volumen.value_changed.connect(_actualizar_volumen)
	modo_pantalla.item_selected.connect(_cambiar_pantalla)
	_mostrar("principal")

func _estilizar_botones() -> void:
	for boton in find_children("*", "Button", true, false):
		Globales.style_button(boton)

func _mostrar(panel: String) -> void:
	panel_principal.visible = panel == "principal"
	panel_niveles.visible = panel == "niveles"
	panel_ajustes.visible = panel == "ajustes"

func _actualizar_volumen(valor: float) -> void:
	Globales.volume = valor
	Globales.apply_settings()
	Globales.save_settings()
	etiqueta_volumen.text = "Volumen: %d%%" % int(valor * 100.0)

func _cambiar_pantalla(indice: int) -> void:
	Globales.window_mode = indice
	Globales.apply_settings()
	Globales.save_settings()

func _iniciar() -> void:
	Globales.new_game(1)

func _process(delta: float) -> void:
	parpadeo -= delta
	var opacidad := 1.0
	if parpadeo > 0.0:
		opacidad = 0.35 if fmod(parpadeo, 0.1) < 0.05 else 1.0
	elif randf() < 0.004:
		parpadeo = 0.4
	titulo.modulate.a = opacidad
