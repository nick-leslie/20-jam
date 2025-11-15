package game
/*
import "core:path"
This file is the starting point of your game.

Some important procedures are:
- game_init_window: Opens the window
- game_init: Sets up the game state
- game_update: Run once per frame
- game_should_close: For stopping your game when close button is pressed
- game_shutdown: Shuts down game and frees memory
- game_shutdown_window: Closes window

The procs above are used regardless if you compile using the `build_release`
script or the `build_hot_reload` script. However, in the hot reload case, the
contents of this file is compiled as part of `build/hot_reload/game.dll` (or
.dylib/.so on mac/linux). In the hot reload cases some other procedures are
also used in order to facilitate the hot reload functionality:

- game_memory: Run just before a hot reload. That way game_hot_reload.exe has a
	pointer to the game's memory that it can hand to the new game DLL.
- game_hot_reloaded: Run after a hot reload so that the `g` global
	variable can be set to whatever pointer it was in the old DLL.

NOTE: When compiled as part of `build_release`, `build_debug` or `build_web`
then this whole package is just treated as a normal Odin package. No DLL is
created.
*/

// import "core:c"
import "base:runtime"
// import "core:path"
import "core:fmt"
import "core:math/linalg"
import rl "vendor:raylib"
import clay "libs/clay"
// import "core:slice/heap"
import "core:container/priority_queue"
PIXEL_WINDOW_HEIGHT :: TILE_SIZE * 20

WORLD_WIDTH  :: 25
WORLD_HEIGHT :: 25
WORLD_TILE_AMOUNT  :: WORLD_HEIGHT * WORLD_WIDTH
TILE_SIZE :: 32
Game_Memory :: struct {
    run:bool,
	tiles:[WORLD_TILE_AMOUNT]Tile,
	towers:[127]Tower,//the max pos of i8
	next_tower_index:i8,
	current_game_time:f32,
	gold:i32,
	game_state:Game_State, // does this work
	cam_pos:rl.Vector2,
	clay_arena:clay.Arena,
}
// should this be a union
Game_State :: union {
    Main_Menu,
    Level,
    Simulation,
    Wave_Cutscene,
}
Main_Menu :: struct {}
// does this suck that we have an enum and a union yes.
// but I cant figure out how to do it without this in a nice clean way
tower_placement_state :: enum {
    NoTower,
    Archer_Tower,
    Wizard_Tower,
}
tower_place_status :: enum {
    no_status,
    success,
    tower_already_on_tile,
    cant_place_on_tower,
    no_tile,
}
Level :: struct {
    tower_placement_state:tower_placement_state,
    failed_to_place_flag:tower_place_status, // failed to place a tower use this to trigger sfx or animation
}
Simulation :: struct {}
Wave_Cutscene :: struct {}

Tile :: struct {
    using pos:[2]i32, // we only store col and row bc we can then translate into world space
    sprite_offset:i32,
    tower_index:i8, // we could store this as the top flag negitive means no tower
    tile_type:Tile_Type,
}

Tile_Type :: enum {
    path,
    grass,
}

// should we make this a mega struct? would that allow for more imergent gameplay
Tower :: struct {
    placed_tile:^Tile,//can have reffrence because tiles will always outlive towers
    radius:i32,
    cost:i32,
    type:Tower_Type,
}

Tower_Type :: union #no_nil {
    Archer_Tower, // this will be the default value but this means that we dont need to check against nil every time
    Wizard_Tower,
    Buff_Tower,
}

Archer_Tower :: struct {
    dammage:i32,
    speed:i32, // Im doing this as an i32 that way the world is messured in time steps
}
Wizard_Tower :: struct {
    dammage:i32,
    speed:i32, // Im doing this as an i32 that way the world is messured in time steps
}

Buff_Tower :: struct {

}
// I think that this is also a cool way to plan for later
House_Tower :: struct {
    gold_per_wave:i32,
}

g: ^Game_Memory



setup :: proc() {
	g = new(Game_Memory)
	// clay init
	min_memory_size := clay.MinMemorySize()
    memory := make([^]u8, min_memory_size)
    arena: clay.Arena = clay.CreateArenaWithCapacityAndMemory(uint(min_memory_size), memory)
    clay.Initialize(arena, {1080, 720}, { handler = error_handler })
    clay.SetMeasureTextFunction(measure_text, nil)
	//todo replace this with ether loading levels or world generation

	g^ = Game_Memory{
        run=true,
        tiles=random_walk(),
        current_game_time=20.0,
        gold=100,
        game_state=Level{},
        cam_pos=rl.Vector2{(WORLD_WIDTH/2)*TILE_SIZE + (TILE_SIZE/2),(WORLD_HEIGHT/2)*TILE_SIZE + (TILE_SIZE/2)},
        clay_arena=arena,// todo do we want to draw centred
	}
}

update :: proc() {
    // clay.SetPointerState(
    //     { mouse_pos_x, mouse_pos_y },
    //     is_mouse_down,
    // )
	switch &l in g.game_state {
	case Main_Menu:
        fmt.printfln("in main menue")
        // fmt.printf("")
	case Level:
        g.current_game_time -= rl.GetFrameTime()
        if g.current_game_time < 0 {
            g.game_state = Simulation{}
        }
        switch l.tower_placement_state {
        case.NoTower:
            if rl.IsKeyPressed(.ONE){
                l.tower_placement_state = .Archer_Tower
            } else if rl.IsKeyPressed(.TWO) {
                l.tower_placement_state = .Wizard_Tower
            }
        case.Archer_Tower:
            if rl.IsKeyPressed(.ONE){
                l.tower_placement_state = .NoTower
            } else if rl.IsKeyPressed(.TWO) {
                l.tower_placement_state = .Wizard_Tower
            }

            if rl.IsMouseButtonPressed(.LEFT) {
                fmt.printfln("placing archer tower")
                try_place_tower( Tower{
                    radius=2,
                    cost=20,
                    type = Archer_Tower{
                        20,
                        20,
                    },
                })
            }
        case.Wizard_Tower:
            if rl.IsKeyPressed(.ONE){
                l.tower_placement_state = .Archer_Tower
            } else if rl.IsKeyPressed(.TWO) {
                l.tower_placement_state = .NoTower
            }
            if rl.IsMouseButtonPressed(.LEFT) {
                fmt.printfln("placing wizzard tower")
                try_place_tower(Tower{
                    radius=1,
                    cost=50,
                    type = Wizard_Tower{
                        dammage=50,
                        speed=10,
                    },
                })
            }
        }

	case Simulation:
	    fmt.printfln("in simulation")
		//we need to simulate all of the wave in one shot
	case Wave_Cutscene:
        fmt.printfln("cutscene")
        // fmt.printf("")
	}

	if rl.IsKeyPressed(.ESCAPE) {
		g.run = false
	}
}

try_place_tower :: proc(tower:Tower) -> tower_place_status {
    tower := tower // explicet clone of tower do we want a clone here
    //todo find what tile to check
    // we may want to do some math to find the closest tile instead of looping
    // but also protype vibe
    // could we do mouse pos/ tile size?
    for i := 0; i<WORLD_TILE_AMOUNT;i +=1 {
        tile:=&g.tiles[i]
        mouse_pos := rl.GetScreenToWorld2D(rl.GetMousePosition(), game_camera())
        if rl.CheckCollisionPointRec(mouse_pos,{auto_cast (tile.x*TILE_SIZE), auto_cast(tile.y * TILE_SIZE),TILE_SIZE,TILE_SIZE}) {
            if tile.tower_index > 0 {
                return tower_place_status.tower_already_on_tile // we already have a tower
            }
            tower.placed_tile = tile
            g.towers[g.next_tower_index] = tower
            tile.tower_index = g.next_tower_index
            g.next_tower_index +=1
            return tower_place_status.success
        }
    }
    return tower_place_status.no_tile
}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)

	input: rl.Vector2

	if rl.IsKeyDown(.UP) || rl.IsKeyDown(.W) {
		input.y -= 1
	}
	if rl.IsKeyDown(.DOWN) || rl.IsKeyDown(.S) {
		input.y += 1
	}
	if rl.IsKeyDown(.LEFT) || rl.IsKeyDown(.A) {
		input.x -= 1
	}
	if rl.IsKeyDown(.RIGHT) || rl.IsKeyDown(.D) {
		input.x += 1
	}

	input = linalg.normalize0(input)
	g.cam_pos += input * rl.GetFrameTime() * 100

	switch l in g.game_state {
	case Main_Menu:
	    rl.DrawText(fmt.ctprintf("main menu"), 5, 5, 8, rl.WHITE)
	case Level:
    	rl.BeginMode2D(game_camera())
        for i:i32 = 0; i < WORLD_TILE_AMOUNT; i +=1 {
            draw_tile(g.tiles[i] )
        }
        rl.DrawCircle(auto_cast g.cam_pos.x,auto_cast g.cam_pos.y,8,rl.BLACK)
    	rl.EndMode2D()
    	rl.BeginMode2D(ui_camera())
    	// NOTE: `fmt.ctprintf` uses the temp allocator. The temp allocator is
    	// cleared at the end of the frame by the main application, meaning inside
    	// `main_hot_reload.odin`, `main_release.odin` or `main_web_entry.odin`.
    	rl.DrawText(fmt.ctprintf("game time %f", g.current_game_time), 5, 5, 8, rl.WHITE)

    	rl.EndMode2D()

	case Wave_Cutscene:
	case Simulation:
	    // todo draw the simulation menue.
	}


	rl.EndDrawing()
}

layout_game_ui :: proc() ->  clay.ClayArray(clay.RenderCommand) {
    clay.BeginLayout()



    return clay.EndLayout()
}

draw_tile :: proc(tile:Tile) {
    switch tile.tile_type {
    case .grass:
        rl.DrawRectangle(tile.x*TILE_SIZE, tile.y * TILE_SIZE,TILE_SIZE,TILE_SIZE,rl.GREEN)
    case .path:
        rl.DrawRectangle(tile.x*TILE_SIZE, tile.y * TILE_SIZE,TILE_SIZE,TILE_SIZE,rl.BROWN)
    }
    rl.DrawRectangleLines(tile.x*TILE_SIZE, tile.y * TILE_SIZE,TILE_SIZE,TILE_SIZE,rl.BLACK)
    if tile.tower_index > 0 {
        draw_tower(tile,tile.tower_index)
    }
}
//todo draw radiuses
draw_tower :: proc(tile:Tile,tower_index:i8) {
   tower := g.towers[tower_index]
     #partial switch t in tower.type { //todo this partial is temporary that way I dont need to pick shapes for all
    case Archer_Tower:
        rl.DrawRectangle(tile.x*TILE_SIZE+5, tile.y * TILE_SIZE+5,TILE_SIZE-15,TILE_SIZE-15,rl.DARKBROWN)
    case Wizard_Tower:
        rl.DrawRectangle(tile.x*TILE_SIZE+5, tile.y * TILE_SIZE+5,TILE_SIZE-15,TILE_SIZE-15,rl.GRAY)
    }
}

game_camera :: proc() -> rl.Camera2D {
	w := f32(rl.GetScreenWidth())
	h := f32(rl.GetScreenHeight())

	return {
		zoom = h/PIXEL_WINDOW_HEIGHT,
		target = g.cam_pos,
		offset = { w/2, h/2 },
	}
}

ui_camera :: proc() -> rl.Camera2D {
	return {
		zoom = f32(rl.GetScreenHeight())/PIXEL_WINDOW_HEIGHT,
	}
}

//
//

generate_world :: proc(checkpoint_num:int) -> [WORLD_TILE_AMOUNT]Tile {
   	tiles := [WORLD_HEIGHT*WORLD_HEIGHT]Tile{}
    x:i32 = 0
    y:i32 = 0
    for i:i32 = 0; i < WORLD_TILE_AMOUNT; i +=1 {
        if i % WORLD_WIDTH == 0 {
            y += 1
            x = 0
        }
        // todo replace with a draw tile
        tiles[i] = Tile {
            x=x,
            y=y,
            sprite_offset=0,
            tower_index=-1,
            tile_type=.grass,
        }
        x+=1
    }
    // start with wave funtion collaps to gennerate surounding world
    // forests lakes etc

    // sample random checkpoints make it always ether left to right or top to bottem. then sample at random x and y. add an order to points
    check_points := make([dynamic][2]int,checkpoint_num)
    defer delete(check_points)
    for i := 0; i< checkpoint_num; i+=1 {
        // my funtional brain tells me this is bad but my impartive brain says go off twin I see no problems reusing x and y
        x = rl.GetRandomValue(0,WORLD_WIDTH-1)
        y = rl.GetRandomValue(0,WORLD_HEIGHT-1)
        tile_index := x + y * WORLD_WIDTH
        tiles[tile_index].tile_type = .path
        fmt.println([2]int{auto_cast x,auto_cast y})
        check_points[i]=[2]int{auto_cast x,auto_cast y}
    }
    // path,ok := a_star(tiles,check_points[0]).?
    // defer delete(path)
    // fmt.println(path)
    // if !ok do return tiles // early return if a* fails
    // for i:= 0; i< len(path);i+=1 {
    //     tile_index := path[i].x + path[i].y * WORLD_WIDTH
    //     tiles[tile_index].tile_type = .path
    // }

    // use a* to route to checkpoints

    return tiles
}

// algos
//
AStarTile :: struct {
    using pos: [2]int,
    f_score:int,
}
min_compare :: proc(a:AStarTile,b:AStarTile) -> bool {
    return a.f_score > b.f_score // make this a min heap
}

// swap:: proc(q: []$T, i, j: int) {
//     fmt.printfln("running swap")
//     tmp := q[i]
//     q[i] = q[t]
//     q[t] = tmp
// }
a_star :: proc(world:[WORLD_TILE_AMOUNT]Tile,goal:[2]int) -> Maybe([dynamic][2]int){
    fmt.printfln("we are in a*")
    fmt.print("goal:")
    fmt.println(goal)
    //use priority queue see if there is a swap implmentaton given
    open_set := priority_queue.Priority_Queue(AStarTile) {}
    priority_queue.init(&open_set,min_compare,priority_queue.default_swap_proc(AStarTile))
    priority_queue.push(&open_set,AStarTile {
        [2]int{0,0},
        0,
    })
    defer priority_queue.destroy(&open_set)


    came_from := make(map[[2]int][2]int)
    defer delete(came_from)

    gscore := make(map[[2]int]int) // we need to set the default value to infinity figure out how to do this
    defer delete(gscore)

    fscore := make(map[[2]int]int)
    defer delete(fscore)
    fmt.printfln("setup done")

    for priority_queue.len(open_set) > 0 {
            fmt.printfln("begining pop")
            current,ok_pop := priority_queue.pop_safe(&open_set)
            if !ok_pop {
                return nil
            }
            fmt.printfln("pop done")
            fmt.println(current)
            if current.pos == goal {
                // todo reconstruct path
                fmt.printfln("done path finding :)")
                path := make([dynamic][2]int)
                back_track_current := came_from[current]
                for back_track_current != {0,0} {
                    append(&path,back_track_current)
                    back_track_current = came_from[back_track_current] // todo error check here
                }
                return path
            }
            // this is an infinite loop
            //      0,+1
            // -1,0 c +1,0
            //      0,-1
            //
            checks := [4][2]int{{0,1},{0,-1},{-1,0},{1,0}}
            for i := 0;i<len(checks);i+=1 {
                current_gscore := gscore[current.pos]
                x := checks[i].x
                y := checks[i].y
                check_pos := (current.x+x) + (current.y + y) * WORLD_WIDTH
                neighbor_pos :=[2]int{current.x+x,current.y+y}
                if neighbor_pos.x <0 || neighbor_pos.y < 0 {
                    fmt.println("we skip bc negatives")
                    continue
                }
                if abs(x) == abs(y) {
                    fmt.printf("skip bc corners")
                    continue
                }
                fmt.printfln("%d,%d sub %d %d",x,y,current.x-x,current.y-y)
                fmt.println(neighbor_pos)
                if check_pos < 0 || x > WORLD_WIDTH || y > WORLD_HEIGHT || check_pos > WORLD_TILE_AMOUNT-1 || neighbor_pos == current.pos {
                    fmt.println("we skip bc bounds")
                    fmt.printfln("%d,%d",x,y)
                    fmt.println(neighbor_pos)
                    fmt.println(check_pos)
                    fmt.println(check_pos > WORLD_TILE_AMOUNT-1)
                    fmt.println(check_pos < 0)
                    fmt.println(neighbor_pos == current.pos)
                    continue // early skip if we are in the negatives
                }
                dist := distance(
                    world[current.x + current.y * WORLD_WIDTH],
                    world[check_pos],
                )
                tentative_gscore := current_gscore + dist
                neighbor_score,ok := gscore[neighbor_pos]


                if tentative_gscore < neighbor_score || ok == false {
                    came_from[neighbor_pos] = current
                    gscore[neighbor_pos] = tentative_gscore
                    neighbor_Fscore := tentative_gscore + h(world[(current.x+x) + (current.y + y) * WORLD_WIDTH])
                    fscore[neighbor_pos] = neighbor_Fscore
                    neighbor_astar := AStarTile{
                        pos=neighbor_pos,
                        f_score=neighbor_Fscore,
                    }
                    //todo if neighbor not in openSet
                    if includes_item(open_set.queue,neighbor_astar) == false {
                        priority_queue.push(&open_set,neighbor_astar)
                    }
                } else {
                    fmt.println("not adding to queue ")
                }
            }
        // fmt.println(open_set)
        // return nil
    }
    return nil
}

includes_item :: proc(arr:[dynamic]$T,item:T) -> bool {
    for i := 0; i<len(arr); i+=1 {
        if (arr[i] == item) {
            return true
        }
    }
    return false
}

h::proc(node:Tile) -> int{
    //todo change h based on the tile type
    return 1
}

distance :: proc(a:Tile,b:Tile) -> int {
   return auto_cast (abs(a.pos.x-b.pos.x) + abs(a.pos.y -b.pos.y))
}

random_walk:: proc() -> [WORLD_TILE_AMOUNT]Tile {
   	tiles := [WORLD_HEIGHT*WORLD_HEIGHT]Tile{}
    x:i32 = 0
    y:i32 = 0
    for i:i32 = 0; i < WORLD_TILE_AMOUNT; i +=1 {
        if i % WORLD_WIDTH == 0 {
            y += 1
            x = 0
        }
        // todo replace with a draw tile
        tiles[i] = Tile {
            x=x,
            y=y,
            sprite_offset=0,
            tower_index=-1,
            tile_type=.grass,
        }
        x+=1
    }
    pos := [2]int{0,WORLD_HEIGHT/2}
    path := make([dynamic][2]int)
    append(&path,pos)
    defer delete(path)
    heading := [2]int{1,0}
    moves_in_pos := 0
    for pos.x < WORLD_WIDTH-1 && pos.y < WORLD_HEIGHT-1 {
        if moves_in_pos < 2 {
            moves_in_pos+=1
            if pos.x + heading.x < 0 || pos.y+heading.y < 0 {
                heading = [2]int{1,0}
                moves_in_pos=0
                continue
            }
            pos.x += heading.x
            pos.y += heading.y
            append(&path,pos)
            continue
        }
        choice := rl.GetRandomValue(0,4)
        fmt.printfln("choice %d",choice)
        switch choice {
        case 0:
            fallthrough
        case 1:
            fallthrough
        case 2:
            fallthrough
        case 3:
            if pos.x + heading.x >= 0 && pos.y+heading.y >=0 {
                pos.x += heading.x
                pos.y += heading.y
                fmt.printfln("pos:%d,%d,heading %d,%d",pos.x,pos.y,heading.x,heading.y)
                moves_in_pos+=1
            } else {
                // pick new heading
                heading = [2]int{1,0}
                moves_in_pos=0
            }
        case 4:
            last_heading := heading
            // todo simplify this
            for last_heading == heading {
                heading_choice := rl.GetRandomValue(1,3)

                switch heading_choice {
                case 1:
                    heading = [2]int{1,0}
                case 2:
                    prop_heading := [2]int{0,1}

                    if last_heading.y - prop_heading.y != 0 {
                        heading = prop_heading
                    } else {
                        heading = [2]int{1,0}
                        break
                    }
                case 3:
                    prop_heading := [2]int{0,-1}
                    if last_heading.y + prop_heading.y != 0 {
                        fmt.printfln("gaming")
                        heading = prop_heading
                    } else {
                        heading = [2]int{1,0}
                        break
                    }
                }
                moves_in_pos=0
            }
        } // could do 0 and 3 because no going same direction
        append(&path,pos)
    }
    //todo apply the path to the tiles
    for i := 0; i< len(path);i+=1 {
        tile := path[i]
        index := tile.x+tile.y*WORLD_WIDTH
        if index > WORLD_TILE_AMOUNT {
            fmt.printfln("%d %d %d",tile.x,tile.y,index)
        }
        tiles[index].tile_type = .path
    }

    return tiles
}


// api
@(export)
game_update :: proc() {
	update()
	draw()

	// Everything on tracking allocator is valid until end-of-frame.
	free_all(context.temp_allocator)
}

@(export)
game_init_window :: proc() {
	rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(1280, 720, "Odin + Raylib + Hot Reload template!")
	rl.SetWindowPosition(200, 200)
	rl.SetTargetFPS(500)
	rl.SetExitKey(nil)
}

@(export)
game_init :: proc() {
	setup()
	game_hot_reloaded(g)
}

@(export)
game_should_run :: proc() -> bool {
	when ODIN_OS != .JS {
		// Never run this proc in browser. It contains a 16 ms sleep on web!
		if rl.WindowShouldClose() {
			return false
		}
	}

	return g.run
}

@(export)
game_shutdown :: proc() {
    free(g.clay_arena.memory)
	free(g)
}

@(export)
game_shutdown_window :: proc() {
	rl.CloseWindow()
}

@(export)
game_memory :: proc() -> rawptr {
	return g
}

@(export)
game_memory_size :: proc() -> int {
	return size_of(Game_Memory)
}

@(export)
game_hot_reloaded :: proc(mem: rawptr) {
	g = (^Game_Memory)(mem)

	// Here you can also set your own global variables. A good idea is to make
	// your global variables into pointers that point to something inside `g`.
}

@(export)
game_force_reload :: proc() -> bool {
	return rl.IsKeyPressed(.F5)
}

@(export)
game_force_restart :: proc() -> bool {
	return rl.IsKeyPressed(.F6)
}

// In a web build, this is called when browser changes size. Remove the
// `rl.SetWindowSize` call if you don't want a resizable game.
game_parent_window_size_changed :: proc(w, h: int) {
	rl.SetWindowSize(i32(w), i32(h))
}

error_handler :: proc "c" (errorData: clay.ErrorData) {
    // I had to add this because of the c but I dont know what it means hopefully we have no errors :)
    context = runtime.default_context()
    fmt.printfln("clay error: %s",errorData.errorText)
}

measure_text :: proc "c" (
    text: clay.StringSlice,
    config: ^clay.TextElementConfig,
    userData: rawptr,
) -> clay.Dimensions {
    // clay.TextElementConfig contains members such as fontId, fontSize, letterSpacing, etc..
    // Note: clay.String->chars is not guaranteed to be null terminated
    return {
        width = f32(text.length * i32(config.fontSize)),
        height = f32(config.fontSize),
    }
}
