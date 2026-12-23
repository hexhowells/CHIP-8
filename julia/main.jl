ENV["TACHIKOMA_WIN_CONSOLE_INPUT"] = "0"

include("cpu.jl")

using REPL
using Tachikoma

@tachikoma_app


const SCREEN_ROWS = 32
const SCREEN_COLS = 64
const FRAME_RATE = 60
const CYCLES_PER_FRAME = 8

const KEYMAP = Dict(
    '1' => 0x01, '2' => 0x02, '3' => 0x03, '4' => 0x0C,
    'q' => 0x04, 'w' => 0x05, 'e' => 0x06, 'r' => 0x0D,
    'a' => 0x07, 's' => 0x08, 'd' => 0x09, 'f' => 0x0E,
    'z' => 0x0A, 'x' => 0x00, 'c' => 0x0B, 'v' => 0x0F,
)


@kwdef mutable struct Emu <: Model
    cpu::CPU = CPU()
    quit::Bool = false
end

should_quit(model::Emu) = model.quit


function init_emu()
    rom = length(ARGS) > 0 ? ARGS[1] : joinpath(@__DIR__, "..", "roms", "test-opcode.ch8")

    emu = Emu()
    load_rom!(emu.cpu, rom)
    
    return emu
end


function update!(model::Emu, event::KeyEvent)
    if event.key == :escape || event.key == :ctrl_c
        model.quit = true
    elseif event.key == :char
        key = lowercase(event.char)
        if haskey(KEYMAP, key)
            press_key!(model.cpu, KEYMAP[key], true)
        end
    end
end


function draw_text!(buffer, start_x::Int, row_y::Int, max_width::Int, text::String, style)
    for (offset, char) in enumerate(text)
        offset > max_width && break
        set_char!(buffer, start_x + offset - 1, row_y, char, style)
    end
end


function show_state!(area, buffer, cpu)
    state = [
        "CHIP-8 CPU State", 
        "================", "",
        "[pc]     $(cpu.pc)", 
        "[i]      $(cpu.i)",
        "[sp]     $(cpu.sp)",
        "[opcode] $(cpu.opcode)",
        "[oprand] $(cpu.oprand)",
        "[vc]     $(join(Int.(cpu.vc), " "))",
    ]
    
    for i in eachindex(state)
        draw_text!(buffer, area.x+130, area.y+i+2, area.width, state[i], tstyle(:accent))
    end
end


function view(model::Emu, frame::Frame)
    for _ in 1:CYCLES_PER_FRAME
        clock!(model.cpu)
    end
    fill!(model.cpu.keys, 0x00)

    area = frame.area
    buffer = frame.buffer

    header = "CHIP-8 Emulator | [Esc/ctrl+c] Quit"
    draw_text!(buffer, area.x+130, area.y, area.width, header, tstyle(:success))

    show_state!(area, buffer, model.cpu)

    for row in 1:SCREEN_ROWS, col in 1:SCREEN_COLS
        y_offset = area.y + row - 1
        x_offset_1 = area.x + (col*2)-1
        x_offset_2 = area.x + (col*2)
        if model.cpu.screen[row, col] != 0x00
            set_char!(buffer, x_offset_1, y_offset, '█', tstyle(:text))
            set_char!(buffer, x_offset_2, y_offset, '█', tstyle(:text))
        else
            set_char!(buffer, x_offset_1, y_offset, '·', tstyle(:text_dim))
            set_char!(buffer, x_offset_2, y_offset, ' ', tstyle(:text_dim))
        end
    end
end


emu = init_emu()
app(emu)