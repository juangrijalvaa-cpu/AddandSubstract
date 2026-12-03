`default_nettype none
`timescale 1ns / 1ps

module tt_um_Suma_Resta (
    input  wire [7:0] ui_in,    // Entradas dedicadas: ui_in[3:0] = A, ui_in[7:4] = B
    output wire [7:0] uo_out,   // Salidas dedicadas: uo_out[6:0] = seg[6:0] (g..a)
    input  wire [7:0] uio_in,   // Pines bidireccionales (entrada): uio_in[0] = M, uio_in[1] = Cin
    output wire [7:0] uio_out,  // Pines bidireccionales (salida): uio_out[7:4] = an[3:0]
    output wire [7:0] uio_oe,   // Habilitación de salida: 1 = salida, 0 = entrada
    input  wire       ena,      // Habilitación del diseño (siempre 1 cuando está energizado)
    input  wire       clk,      // Reloj del sistema
    input  wire       rst_n     // Reset activo en bajo
);

    // Mapeo de señales internas según el pinout de info.yaml
    wire [3:0] A   = ui_in[3:0];
    wire [3:0] B   = ui_in[7:4];
    wire       M   = uio_in[0];
    wire       Cin = uio_in[1];

    reg  [6:0] seg;
    reg  [3:0] an;

    // 1. Operación aritmética y extracción de signo/magnitud (-16 a +31)
    wire signed [5:0] res = (M == 1'b0) ?
                            $signed({2'b00, A} + {2'b00, B} + {5'b00000, Cin}) :
                            $signed({2'b00, A} - {2'b00, B} - {5'b00000, Cin});

    wire              neg     = res[5];
    wire        [5:0] abs_res = neg ? -res : res;
    wire        [4:0] mag     = abs_res[4:0];

    // 2. Decodificador de magnitud (0 a 31) a dos dígitos de 7 segmentos
    reg [13:0] digitos;
    always @(*) begin
        case (mag)
            //            Decenas  Unidades  ({g,f,e,d,c,b,a})
            5'd0:    digitos = 14'b1000000_1000000; // 00
            5'd1:    digitos = 14'b1000000_1111001; // 01
            5'd2:    digitos = 14'b1000000_0100100; // 02
            5'd3:    digitos = 14'b1000000_0110000; // 03
            5'd4:    digitos = 14'b1000000_0011001; // 04
            5'd5:    digitos = 14'b1000000_0010010; // 05
            5'd6:    digitos = 14'b1000000_0000010; // 06
            5'd7:    digitos = 14'b1000000_1111000; // 07
            5'd8:    digitos = 14'b1000000_0000000; // 08
            5'd9:    digitos = 14'b1000000_0010000; // 09
            5'd10:   digitos = 14'b1111001_1000000; // 10
            5'd11:   digitos = 14'b1111001_1111001; // 11
            5'd12:   digitos = 14'b1111001_0100100; // 12
            5'd13:   digitos = 14'b1111001_0110000; // 13
            5'd14:   digitos = 14'b1111001_0011001; // 14
            5'd15:   digitos = 14'b1111001_0010010; // 15
            5'd16:   digitos = 14'b1111001_0000010; // 16
            5'd17:   digitos = 14'b1111001_1111000; // 17
            5'd18:   digitos = 14'b1111001_0000000; // 18
            5'd19:   digitos = 14'b1111001_0010000; // 19
            5'd20:   digitos = 14'b0100100_1000000; // 20
            5'd21:   digitos = 14'b0100100_1111001; // 21
            5'd22:   digitos = 14'b0100100_0100100; // 22
            5'd23:   digitos = 14'b0100100_0110000; // 23
            5'd24:   digitos = 14'b0100100_0011001; // 24
            5'd25:   digitos = 14'b0100100_0010010; // 25
            5'd26:   digitos = 14'b0100100_0000010; // 26
            5'd27:   digitos = 14'b0100100_1111000; // 27
            5'd28:   digitos = 14'b0100100_0000000; // 28
            5'd29:   digitos = 14'b0100100_0010000; // 29
            5'd30:   digitos = 14'b0110000_1000000; // 30
            5'd31:   digitos = 14'b0110000_1111001; // 31
            default: digitos = 14'b1111111_1111111; // Apagado
        endcase
    end

    // 3. Contador para multiplexado de los 4 dígitos del display con reset síncrono/asíncrono
    reg [17:0] cont;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cont <= 18'd0;
        else
            cont <= cont + 18'd1;
    end

    // 4. Multiplexor de ánodos y segmentos
    always @(*) begin
        case (cont[17:16])
            2'b00: begin
                an  = 4'b1110;                        // Unidades (an0)
                seg = digitos[6:0];
            end
            2'b01: begin
                an  = 4'b1101;                        // Decenas (an1)
                seg = digitos[13:7];
            end
            2'b10: begin
                an  = 4'b1011;                        // Signo negativo (an2)
                seg = neg ? 7'b0111111 : 7'b1111111;
            end
            default: begin
                an  = 4'b1111;                        // Dígito 3 apagado (an3)
                seg = 7'b1111111;
            end
        endcase
    end

    // Asignación de salidas de Tiny Tapeout
    assign uo_out  = {1'b0, seg};       // uo[6:0] = segg..sega, uo[7] sin usar en 0
    assign uio_out = {an, 4'b0000};     // uio[7:4] = an[3:0], uio[3:0] en 0
    assign uio_oe  = 8'b1111_0000;      // uio[7:4] como salidas, uio[3:0] como entradas

    // Evita advertencias de señales sin usar en Verilator
    wire _unused = &{ena, uio_in[7:2], 1'b0};

endmodule
