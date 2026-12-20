extends Node2D
## The menus share a centre at (420, 262.5). Extend the canvas around it
## and use two viewport pixels per drawing unit for the type and line art.
const SCREEN_CENTER:=Vector2(420,262.5)
const SCREEN_SIZE:=Vector2(960,540)
const SCREEN:=Rect2(SCREEN_CENTER-SCREEN_SIZE*.5,SCREEN_SIZE)

func fit_screen() -> void:
	scale=Vector2(2,2)
	position=-SCREEN.position*scale
