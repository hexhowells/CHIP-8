include("cpu.jl")
using REPL


function get_key()
    terminal = REPL.terminal.TTYTerminal("", stdin, stdout, stderr)
    REPL.Terminals.raw!(terminal, true)
    try
        return read(stdin, Char)
    finally
        REPL.Terminals.raw!(terminal, false)
    end
end


rom = length(ARGS) > 0 ? ARGS[1] : joinpath(@__DIR__, "..", "roms", "test-opcode.ch8")

frame_rate = 60
cycles_per_frame = 8

cpu = CPU()
load_rom(cpu, rom)

while true
    for _ in 1:cycles_per_frame
        clock!(cpu)
    end
    
    if cpu.screen_changed
        display_screen(cpu)
        cpu.screen_changed = false
    end

    key = get_key()

    sleep(1 / frame_rate)
end
