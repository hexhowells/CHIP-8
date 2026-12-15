struct INSTRUCTION
    name::String
    operate::Function
end


mutable struct CPU
    pc::UInt16
    i::UInt16
    vc::Vector{UInt8, 16}
    stack::Vector{UInt16, 16}
    sp::UInt16
    keys::Vector{UInt8, 16}
    memory::Vector{UInt8, 4096}
    screen::Matrix{UInt8}
    opcode::UInt8
    oprand::UInt16
    lookup::Vector{INSTRUCTION}
    delay_timer::UInt8
    sound_timer::UInt8

    waiting_for_key::Bool
    wait_key_register::Bool
    wait_key_pressed::Bool
end
