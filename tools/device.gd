extends SceneTree

func _initialize():
	print("DEVICE ", RenderingServer.get_video_adapter_name(), " / ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_current_rendering_driver_name())
	quit()
