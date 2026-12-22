const fontset = UInt8[
	0xF0, 0x90, 0x90, 0x90, 0xF0, # 0
	0x20, 0x60, 0x20, 0x20, 0x70, # 1
	0xF0, 0x10, 0xF0, 0x80, 0xF0, # 2
	0xF0, 0x10, 0xF0, 0x10, 0xF0, # 3
	0x90, 0x90, 0xF0, 0x10, 0x10, # 4
	0xF0, 0x80, 0xF0, 0x10, 0xF0, # 5
	0xF0, 0x80, 0xF0, 0x90, 0xF0, # 6
	0xF0, 0x10, 0x20, 0x40, 0x40, # 7
	0xF0, 0x90, 0xF0, 0x90, 0xF0, # 8
	0xF0, 0x90, 0xF0, 0x10, 0xF0, # 9
	0xF0, 0x90, 0xF0, 0x90, 0x90, # A
	0xE0, 0x90, 0xE0, 0x90, 0xE0, # B
	0xF0, 0x80, 0x80, 0x80, 0xF0, # C
	0xE0, 0x90, 0x90, 0x90, 0xE0, # D
	0xF0, 0x80, 0xF0, 0x80, 0xF0, # E
	0xF0, 0x80, 0xF0, 0x80, 0x80, # F
]


function init_memory()
    mem = zeros(UInt8, 4096)
    mem[1 : length(fontset)] .= fontset
    return mem
end


@kwdef mutable struct CPU
    pc::UInt16 = 0x0200
    i::UInt16 = 0x0000
    vc::Vector{UInt8} = zeros(UInt8, 16)
    stack::Vector{UInt16} = zeros(UInt16, 16)
    sp::UInt16 = 0x0000
    keys::Vector{UInt8} = zeros(UInt8, 16)
    memory::Vector{UInt8} = init_memory()
    screen::Matrix{UInt8} = zeros(UInt8, 32, 64)
    opcode::UInt8 = 0x00
    oprand::UInt16 = 0x0000
    delay_timer::UInt8 = 0x00
    sound_timer::UInt8 = 0x00
    screen_changed::Bool = false
    waiting_for_key::Bool = false
    wait_key_register::UInt8 = 0x00
    wait_key_pressed::Int8 = Int8(-1)
end


function reset!(cpu::CPU)
    cpu.pc = 0x0200
    cpu.waiting_for_key = false
    cpu.i = 0x0000
    cpu.sp = 0x0000
    cpu.delay_timer = 0x00
    cpu.sound_timer = 0x00
    cpu.stack = zeros(UInt16, 16)
    cpu.vc = zeros(UInt8, 16)
    cpu.screen = zeros(UInt8, 32, 64)
    cpu.memory = init_memory()
    cpu.opcode = 0x00
    cpu.oprand = 0x0000
    cpu.keys = zeros(UInt8, 16)
    cpu.screen_changed = false
    cpu.wait_key_register = 0x00
    cpu.wait_key_pressed = Int8(-1)

    return cpu
end


function show_state(cpu::CPU)
    println("CPU state:")
    println("  pc          = 0x$(string(cpu.pc, base=16, pad=4))")
    println("  i           = 0x$(string(cpu.i, base=16, pad=4))")
    println("  vc          = $(cpu.vc)")
    println("  stack       = $(cpu.stack)")
    println("  sp          = $(cpu.sp)")
    println("  opcode      = 0x$(string(cpu.opcode, base=16, pad=2))")
    println("  oprand      = 0x$(string(cpu.oprand, base=16, pad=4))")
    println("  delay_timer = $(cpu.delay_timer)")
    println("  sound_timer = $(cpu.sound_timer)")
end


function display_screen(cpu::CPU)
    print("\033c")  # clear screen, move cursor to home

    for row in eachrow(cpu.screen)
        for pixel in row
            print(pixel == 1 ? '█' : ' ')
        end
        println()
    end
end


function load_rom!(cpu::CPU, filepath::String)
    rom = open(filepath) do io
        buf = Vector{UInt8}(undef, filesize(io))
        read!(io, buf)
        buf
    end

    if length(rom) > length(cpu.memory) - 0x200
        error("ROM is larger than available memory!")
    end

    cpu.memory[0x201:0x200+length(rom)] .= rom
    cpu.pc = 0x200
end


function press_key!(cpu::CPU, num::Integer, down::Bool)
    cpu.keys[num + 1] = down ? 0x01 : 0x00
end


function clock!(cpu::CPU)
    ins = UInt16(cpu.memory[cpu.pc + 1]) << 8 | cpu.memory[cpu.pc + 2]
    cpu.pc += 2

    cpu.opcode = UInt8((ins & 0xF000) >> 12)
    cpu.oprand = ins & 0x0FFF

    run_instruction!(cpu)

    if cpu.delay_timer > 0
        cpu.delay_timer -=1
    end

    if cpu.sound_timer > 0
        cpu.sound_timer -= 1
    end
end


function run_instruction!(cpu::CPU)
    if cpu.opcode == 0x00
        _MAP0!(cpu)
    elseif cpu.opcode == 0x01
        _1NNN!(cpu)
    elseif cpu.opcode == 0x02
        _2NNN!(cpu)
    elseif cpu.opcode == 0x03
        _3XNN!(cpu)
    elseif cpu.opcode == 0x04
        _4XNN!(cpu)
    elseif cpu.opcode == 0x05
        _5XY0!(cpu)
    elseif cpu.opcode == 0x06
        _6XNN!(cpu)
    elseif cpu.opcode == 0x07
        _7XNN!(cpu)
    elseif cpu.opcode == 0x08
        _MAP8!(cpu)
    elseif cpu.opcode == 0x09
        _9XY0!(cpu)
    elseif cpu.opcode == 0x0A
        _ANNN!(cpu)
    elseif cpu.opcode == 0x0B
        _BNNN!(cpu)
    elseif cpu.opcode == 0x0C
        _CXNN!(cpu)
    elseif cpu.opcode == 0x0D
        _DXYN!(cpu)
    elseif cpu.opcode == 0x0E
        _MAPE!(cpu)
    elseif cpu.opcode == 0x0F
        _MAPF!(cpu)
    end
end


function _MAP0!(cpu::CPU)
    n = UInt8(cpu.oprand & 0x000F)
    
    if n == 0x00
        _00E0!(cpu)
    elseif n == 0x0E
        _00EE!(cpu)
    else
        println("Invalid instruction nibble")
    end
end


function _MAP8!(cpu::CPU)
    n = UInt8(cpu.oprand & 0x000F)

    if n == 0x00
        _8XY0!(cpu)
    elseif n == 0x01
        _8XY1!(cpu)
    elseif n == 0x02
        _8XY2!(cpu)
    elseif n == 0x03
        _8XY3!(cpu)
    elseif n == 0x04
        _8XY4!(cpu)
    elseif n == 0x05
        _8XY5!(cpu)
    elseif n == 0x06
        _8XY6!(cpu)
    elseif n == 0x07
        _8XY7!(cpu)
    elseif n == 0x0E
        _8XYE!(cpu)
    else
        println("Invalid instruction nibble")
    end
end


function _MAPE!(cpu::CPU)
    n = UInt8(cpu.oprand & 0x00FF)

    if n == 0x9e
        _EX9E!(cpu)
    elseif n == 0xa1
        _EXA1!(cpu)
    else
        println("Invalid instruction nibble")
    end
end


function _MAPF!(cpu::CPU)
    n = UInt8(cpu.oprand & 0x00FF)

    if n == 0x07
        _FX07!(cpu)
    elseif n == 0x15
        _FX15!(cpu)
    elseif n == 0x18
        _FX18!(cpu)
    elseif n == 0x1E
        _FX1E!(cpu)
    elseif n == 0x0A
        _FX0A!(cpu)
    elseif n == 0x29
        _FX29!(cpu)
    elseif n == 0x33
        _FX33!(cpu)
    elseif n == 0x55
        _FX55!(cpu)
    elseif n == 0x65
        _FX65!(cpu)
    else
        println("Invalid instruction nibble")
    end
end


# clear screen
function _00E0!(cpu::CPU)
    fill!(cpu.screen, 0x00)
    cpu.screen_changed = true
end


# jump
function _1NNN!(cpu::CPU)
    cpu.pc = cpu.oprand & 0x0FFF
end


# return from subroutine
function _00EE!(cpu::CPU)
    cpu.pc = cpu.stack[cpu.sp]
    cpu.stack[cpu.sp] = 0x0000
    cpu.sp -= 1
end


# call subroutine
function _2NNN!(cpu::CPU)
    cpu.sp += 1
    cpu.stack[cpu.sp] = cpu.pc
    cpu.pc = cpu.oprand
end


# skip one instruction if VX == NN
function _3XNN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    if cpu.vc[vx] == (cpu.oprand & 0x00FF)
        cpu.pc += 2
    end
end


# skip one instruction if VX != NN
function _4XNN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    if cpu.vc[vx] != (cpu.oprand & 0x00FF)
        cpu.pc += 2
    end
end


# skip one instruction if VX == VY
function _5XY0!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1

    if cpu.vc[vx] == cpu.vc[vy]
        cpu.pc += 2
    end
end


# skip one instruction if VX != VY
function _9XY0!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1

    if cpu.vc[vx] != cpu.vc[vy]
        cpu.pc += 2
    end
end


# set VX to NN
function _6XNN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.vc[vx] = UInt8(cpu.oprand & 0x00FF)
end


# add
function _7XNN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    nn = UInt8(cpu.oprand & 0x00FF)

    cpu.vc[vx] += nn
end


# set VX to VY
function _8XY0!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1
    cpu.vc[vx] = cpu.vc[vy]
end


# binary OR
function _8XY1!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1
    cpu.vc[vx] |= cpu.vc[vy]
end


# binary AND
function _8XY2!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1
    cpu.vc[vx] &= cpu.vc[vy]
end


# binary XOR
function _8XY3!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1
    cpu.vc[vx] ⊻= cpu.vc[vy]
end


# add VX + VY
function _8XY4!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1

    sum = UInt16(cpu.vc[vx]) + cpu.vc[vy]
    cpu.vc[vx] = UInt8(sum & 0x00FF)
    cpu.vc[16] = UInt8(sum > 0x00FF)
end

# subtract VX - VY
function _8XY5!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1

    if cpu.vc[vx] >= cpu.vc[vy]
        cpu.vc[0x10] = 0x01
    else
        cpu.vc[0x10] = 0x00
    end

    cpu.vc[vx] -= cpu.vc[vy]
end


# subtract VY - VX
function _8XY7!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1

    if cpu.vc[vy] >= cpu.vc[vx]
        cpu.vc[0x10] = 0x01
    else
        cpu.vc[0x10] = 0x00
    end

    cpu.vc[vx] = cpu.vc[vy] - cpu.vc[vx]
end


# 1-bit shift (right)
function _8XY6!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.vc[0x10] = cpu.vc[vx] & 0x01
    cpu.vc[vx] >>= 0x01
end


# 1-bit shift (left)
function _8XYE!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.vc[0x10] = (cpu.vc[vx] & 0x80) >> 0x07
    cpu.vc[vx] <<= 0x01
end


# set index
function _ANNN!(cpu::CPU)
    cpu.i = cpu.oprand & 0x0FFF
end


# jump with offset
function _BNNN!(cpu::CPU)
    cpu.pc = (cpu.oprand & 0x0FFF) + UInt16(cpu.vc[0x01])
end


# random number generator
function _CXNN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    random_u8 = rand(UInt8)
    nn = UInt8(cpu.oprand & 0x00FF)
    
    cpu.vc[vx] = random_u8 & nn
end


# display
function _DXYN!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    vy = Int((cpu.oprand & 0x00F0) >> 4) + 1
    x = Int(cpu.vc[vx]) % 64
    y = Int(cpu.vc[vy]) % 32
    n = Int(cpu.oprand & 0x000F)
    cpu.vc[0x10] = 0

    for r in 1:n
        pixel = cpu.memory[cpu.i + r]
        for c in 0:7
            if (pixel & (0x80 >> c)) != 0
                col = ((x + c) % 64) + 1
                row = ((y + r - 1) % 32) + 1
                if cpu.screen[row, col] == 1
                    cpu.vc[0x10] = 1
                end
                cpu.screen[row, col] ⊻= 1
            end
        end
    end
    cpu.screen_changed = true
end


# skip if key
function _EX9E!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    if cpu.keys[vx] == 0x01
        cpu.pc += 2
    end
end


# skip if not key
function _EXA1!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    if cpu.keys[vx] == 0x00
        cpu.pc += 2
    end
end


# set VX to delay timer
function _FX07!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.vc[vx] = cpu.delay_timer
end


# set delay timer
function _FX15!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.delay_timer = cpu.vc[vx]
end


# set sound timer
function _FX18!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.sound_timer = cpu.vc[vx]
end


# add to index
function _FX1E!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.i += UInt16(cpu.vc[vx])
end


# get key
function _FX0A!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    
    if !cpu.waiting_for_key
        cpu.waiting_for_key = true
        cpu.wait_key_register = vx
        cpu.wait_key_pressed = -1
    end

    if cpu.wait_key_pressed == -1
        for i in 1:16
            if cpu.keys[i] != 0
                cpu.wait_key_pressed = Int8(i)
                break
            end
        end
    end

    if cpu.wait_key_pressed != -1
        if cpu.keys[cpu.wait_key_pressed] == 0
            cpu.vc[cpu.wait_key_register] = UInt8(cpu.wait_key_pressed - 1)
            cpu.waiting_for_key = false
            return
        end
    end

    cpu.pc -= 2
end


# font character
function _FX29!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    cpu.i = UInt16(cpu.vc[vx]) * 0x0005
end


# binary-coded decimal conversion
function _FX33!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1
    val = cpu.vc[vx]

    cpu.memory[cpu.i + 1] = val ÷ 100
    cpu.memory[cpu.i + 2] = (val ÷ 10) % 10
    cpu.memory[cpu.i + 3] = val % 10
end


# store registers into memory
function _FX55!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    for i in 1:vx
        cpu.memory[cpu.i + UInt16(i)] = cpu.vc[i]
    end
end


# load registers from memory
function _FX65!(cpu::CPU)
    vx = Int((cpu.oprand & 0x0F00) >> 8) + 1

    for i in 1:vx
        cpu.vc[i] = cpu.memory[cpu.i + UInt16(i)]
    end
end

