include(joinpath(@__DIR__, "cpu.jl"))

rom = length(ARGS) > 0 ? ARGS[1] : joinpath(@__DIR__, "..", "roms", "test-opcode.ch8")

frame_rate = 60
cycles_per_frame = 10

cpu = CPU()
load_rom(cpu, rom)

while true
    for _ in 1:cycles_per_frame
        clock!(cpu)
        run_instruction(cpu)
    end
    
    if cpu.screen_changed
        display_screen(cpu)
        cpu.screen_changed = false
    end
    sleep(1 / frame_rate)
end
