include("cpu.jl")
using REPL


# chip-8 keypad layout:
#   1 2 3 4
#   q w e r
#   a s d f
#   z x c v
const KEYMAP = Dict(
    '1' => 0x01, '2' => 0x02, '3' => 0x03, '4' => 0x0C,
    'q' => 0x04, 'w' => 0x05, 'e' => 0x06, 'r' => 0x0D,
    'a' => 0x07, 's' => 0x08, 'd' => 0x09, 'f' => 0x0E,
    'z' => 0x0A, 'x' => 0x00, 'c' => 0x0B, 'v' => 0x0F,
)


function main()
    rom = length(ARGS) > 0 ? ARGS[1] : joinpath(@__DIR__, "..", "roms", "test-opcode.ch8")

    frame_rate = 60
    cycles_per_frame = 8

    cpu = CPU()
    load_rom!(cpu, rom)

    terminal = REPL.Terminals.TTYTerminal("", stdin, stdout, stderr)
    REPL.Terminals.raw!(terminal, true)

    keys = Channel{Char}(32)
    reader = @async begin
        try
            while true
                put!(keys, read(stdin, Char))
            end
        catch
            # stdin closed
        end
    end

    running = true
    try
        while running && !istaskdone(reader)
            while isready(keys)
                key = take!(keys)
                if key == '\e'  # esc key - quit the emulator
                    running = false
                    break
                elseif haskey(KEYMAP, key)
                    press_key!(cpu, KEYMAP[key], true)
                end
            end

            for _ in 1:cycles_per_frame
                clock!(cpu)
            end

            if cpu.screen_changed
                display_screen(cpu)
                cpu.screen_changed = false
            end

            fill!(cpu.keys, 0x00)

            sleep(1 / frame_rate)
        end
    finally
        REPL.Terminals.raw!(terminal, false)
    end
end

main()
