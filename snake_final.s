.global _start
.equ VGA, 0x08000000
.equ VGA_END, 0x0803bfff
 
.equ WIDTH, 320
.equ ROW_LENGTH, 0x400 # Length of row IN BYTES
.equ HEIGHT, 240
 
.equ BLACK, 0x0000
.equ WHITE, 0xFFFF
.equ RED, 0xF800
.equ GREEN, 0x9668
.equ BLUE, 0x001F

.equ SNAKE_SIZE, 8
.equ BOARD_WIDTH, 40
.equ BOARD_HEIGHT, 30
.equ BERRY_ID, 0xFE

.equ INITIAL_SNAKE_LEN, 5

# directions
#    2
#    #
# 4 ### 1
#    #
#    8
.equ RIGHT,	0x1
.equ UP, 	0x2
.equ LEFT,	0x4
.equ DOWN,	0x8

# mask/edge registers for jtag uart
 
	.equ	JTAG_DATA, 0xFF201000
	.equ	JTAG_CONTROL, 0xFF201004
 
# IRQ bit patterns
 
	.equ	TIMER, 0x00000001
	.equ	JTAG, 0x00000100
 
# timer
	.equ	TIMER_STATUS, 0xFF202000
	.equ	TIMER_CONTROL, 0xFF202004
	.equ	TIMER_START_LO, 0xFF202008
	.equ	TIMER_START_HI, 0xFF20200C
	.equ	TIMER_SNAP_LO,  0xFF202010
	.equ	TIMER_SNAP_HI,  0xFF202014
 
# timer2
	.equ	TIMER2_STATUS, 	 0xFF202020
	.equ	TIMER2_CONTROL,  0xFF202024
	.equ	TIMER2_START_LO, 0xFF202028
	.equ	TIMER2_START_HI, 0xFF20202C
	.equ	TIMER2_SNAP_LO,  0xFF202030
	.equ	TIMER2_SNAP_HI,  0xFF202034

	.org	0x0000
_start:
	br	main
 
	.org	0x0020	# this is the _exception/interrupt_ address
	br	isr

Init:
	subi	sp, sp, 8
	stw		r2, 0(sp)
	stw		r3, 4(sp)
 
	# JTAG
	movi	r2, 0x1
	movia	r3, JTAG_CONTROL
	stwio	r2, 0(r3)
	# +++ timer1 start
	# 0x017D7840 = 0.5s
	movia	r3, TIMER_START_LO 	#timer start lo
	movi	r2, 0x7840
	stwio	r2, 0(r3)
	movia	r3, TIMER_START_HI 	#timer start hi
	movi	r2, 0x009D
	stwio	r2, 0(r3)
	movia	r3, TIMER_CONTROL
	movi	r2, 0x7				#timer
	stwio	r2, 0(r3)
	# --- timer1 end
	# --- timer2 start
	movia	r3, TIMER2_START_LO 	#timer start lo
	movia	r2, 75
	stwio	r2, 0(r3)
	movia	r3, TIMER2_START_HI 	#timer start hi
	movia	r2, 75
	stwio	r2, 0(r3)
	movia	r3, TIMER2_CONTROL		#assert start and cont
	movi	r2, 0x6				
	stwio	r2, 0(r3)
	# --- timer2 end
	# ienable
	rdctl	r2, ienable
	ori		r2, r2, TIMER
	ori		r2, r2, JTAG
	wrctl	ienable, r2
	# status
	movi	r2, 1
	wrctl	status, r2
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)	
	addi	sp, sp, 8
	ret
 
#--------------------ISR START--------------------#
isr:
	subi	sp, sp, 12
	stw		r2, 0(sp)
	stw		r3, 4(sp)
	stw		ra, 8(sp)	
 
	subi	ea, ea, 4
	rdctl	r2, ipending
 
check_timer:
	andi	r3,	r2, TIMER
	beq		r3, r0, check_jtag

	# clear interrupt
	movia	r3, TIMER_STATUS
	stwio	r0, 0(r3)
	call	Frame
 
check_jtag:
	andi	r3, r2, JTAG
	beq		r3, r0, isr_end
	# check status
	movia	r3, JTAG_DATA
	ldwio	r2, 0(r3)
	andi	r3, r2, 0x8000
	beq		r3, r0, isr_end
	# get data
	andi	r3, r2, 0x00FF
 
 	# handle jtag
check_d:
	movi	r2, 'd'
	beq		r3, r2, is_d
 
check_D:
	movi	r2, 'D'
	bne		r3, r2, check_w
 
is_d:
	# check that you arent currently moving in opposite direction
	movi	r2, LEFT
	ldb		r3, SNAKE_DIRECTION(r0)
	beq		r2, r3, isr_end

	movi	r2, RIGHT
	stb		r2, SNAKE_DIRECTION(r0)	# store in direction memory loc
	br		isr_end
 
check_w:
	movi	r2, 'w'
	beq		r3, r2, is_w
 
check_W:
	movi	r2, 'W'
	bne		r3, r2, check_a
 
is_w:
	# check that you arent currently moving in opposite direction
	movi	r2, DOWN
	ldb		r3, SNAKE_DIRECTION(r0)
	beq		r2, r3, isr_end
	
	movi	r2, UP
	stb		r2, SNAKE_DIRECTION(r0)	# store in direction memory loc
	br		isr_end
 
check_a:
	movi	r2, 'a'
	beq		r3, r2, is_a
 
check_A:
	movi	r2, 'A'
	bne		r3, r2, check_s
 
is_a:
	# check that you arent currently moving in opposite direction
	movi	r2, RIGHT
	ldb		r3, SNAKE_DIRECTION(r0)
	beq		r2, r3, isr_end
	
	movi	r2, LEFT
	stb		r2, SNAKE_DIRECTION(r0)	# store in direction memory loc
	br		isr_end
 
check_s:
	movi	r2, 's'
	beq		r3, r2, is_s
 
check_S:
	movi	r2, 'S'
	bne		r3, r2, isr_end
 
is_s:
	# check that you arent currently moving in opposite direction
	movi	r2, UP
	ldb		r3, SNAKE_DIRECTION(r0)
	beq		r2, r3, isr_end
	
	movi	r2, DOWN
	stb		r2, SNAKE_DIRECTION(r0)	# store in direction memory loc

 
isr_end:
 
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)	
	ldw		ra, 8(sp)	
	addi	sp, sp, 12
	eret
	
#--------------------ISR END--------------------#
 
# FillLength(color, start, length)
FillLength:
	subi	sp, sp, 8
	stw		r4, 0(sp)
	stw		r3, 4(sp)
	muli	r4, r4, 2 #one pixel is 2 bytes
	add		r4, r3, r4
LOOP_FL:
	sthio 	r2, 0(r3)
	addi	r3, r3, 2
	blt		r3, r4, LOOP_FL
	ldw		r4, 0(sp)
	ldw		r3, 4(sp)
	addi	sp, sp, 8
	ret
 
#FillColor(color)
FillColor:
	subi	sp, sp, 12
	stw		r2, 0(sp)
	stw		r3, 4(sp)
	stw		r4, 8(sp)
	movia 	r3, VGA
	movia 	r4, VGA_END
LOOP_FC:
	sthio 	r2, 0(r3)
	addi	r3, r3, 2
	blt		r3, r4, LOOP_FC
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)
	ldw		r4, 8(sp)
	addi	sp, sp, 12
	ret
	
#ColorRectangleWidth(color, x1,y1,width,height)
ColorRectangleWidth:
	subi	sp, sp, 28
	stw		r3, 0(sp)  # x1
	stw		r4, 4(sp)  # y1
	stw		r5, 8(sp)  # width
	stw		r6, 12(sp) # height
	stw		r7, 16(sp) # top left pixel address
	stw		r8, 20(sp) # temp
	stw		ra, 24(sp)
	
	movia 	r7, 0x08000000
	slli	r8, r3, 1 
	or		r7, r7, r8
	slli	r8, r4, 10
	or		r7, r7, r8
	# r7 now has top left pixel
	
	mov		r4, r5 # r4 has width
	mov		r3, r7 # r3 has start
	movia   r5, ROW_LENGTH
CR_ROW_LOOPW:
	call 	FillLength
	add		r3, r3, r5 # add row length
	subi	r6, r6, 1
	bgt		r6, r0, CR_ROW_LOOPW
	
	ldw		r3, 0(sp)  # x1
	ldw		r4, 4(sp)  # y1
	ldw		r5, 8(sp)  # width
	ldw		r6, 12(sp) # height
	ldw		r7, 16(sp) # top left pixel address
	ldw		r8, 20(sp) # temp
	ldw		ra, 24(sp)
	addi	sp, sp, 28
	ret
	
#SetSnakePixel(table,x,y,id)
SetSnakePixel:
	subi	sp, sp, 28
	stw		r2, 0(sp) 
	stw		r3, 4(sp)
	stw		r4, 8(sp)
	stw		r5, 12(sp)
	stw		r6, 16(sp)
	stw		r7, 20(sp)
	stw		ra, 24(sp)
	
	mov		r6, r3	# save
	mov		r7, r4	# save
	
	muli	r4, r4, BOARD_WIDTH # offset due to y
	add		r4, r3, r4
	add		r2, r2, r4
	stb		r5, 0(r2)
	
	# make the pixel white or red
	beq		r5, r0, SSP_IS_BACKGROUND
	bgt		r5, r0, SSP_IS_SNAKE
SSP_IS_APPLE:
	movia	r2,	RED
	br		SSP_DRAW
SSP_IS_SNAKE:
	movia	r2,	WHITE
	br		SSP_DRAW
SSP_IS_BACKGROUND:
	movia	r2,	GREEN
SSP_DRAW:
	mov		r3, r6	# restore
	muli	r3, r3, SNAKE_SIZE
	mov		r4, r7	# restore
	muli	r4, r4, SNAKE_SIZE
	movi	r5, SNAKE_SIZE
	movi	r6, SNAKE_SIZE
	call	ColorRectangleWidth
	
	
	ldw		r2, 0(sp) 
	ldw		r3, 4(sp)
	ldw		r4, 8(sp)
	ldw		r5, 12(sp)
	ldw		r6, 16(sp)
	ldw		r7, 20(sp)
	ldw		ra, 24(sp)
	addi	sp, sp, 28
	ret
	
#GetSnakePixel(table,x,y)
GetSnakePixel:
	subi	sp, sp, 12
	stw		r3, 0(sp)
	stw		r4, 4(sp)

	muli	r4, r4, BOARD_WIDTH # add offset bc of y
	add		r4, r4, r3 # add the offset bc of x
	add		r2, r2, r4 # add the position of the table
	ldb		r3, 0(r2)
	
	mov		r2, r3
	
	ldw		r3, 0(sp)
	ldw		r4, 4(sp)
	addi	sp, sp, 12
	ret

# subtracts from all pixels in the table
#SubtractSnakePixel(table,size)
SubtractSnakePixels:
	subi	sp, sp, 32
	stw		r2, 0(sp) #table
	stw		r3, 4(sp) #size
	stw		r4, 8(sp)
	stw		r5, 12(sp)
	stw		r6, 16(sp)
	stw		r7, 20(sp)
	stw		r8, 24(sp)
	stw		ra, 28(sp)
	
SSP_LOOP:
	ldb		r4, 0(r2)
	# if it is less than 1 dont subtract
	# berry is -1
	ble		r4, r0, SSP_SKIP
	subi	r4, r4, 1
	stb		r4, 0(r2) # update in memory
	bne		r4, r0, SSP_SKIP
	
	# if it is now 0, but was positive before, draw with black (i.e snake pixel gone)
	mov		r7, r2 # save
	mov		r8, r3 # save
	
	#break
	
	
	movi	r3, BOARD_WIDTH
	ldw		r5, 0(sp)
	sub		r2, r2, r5
	div 	r4, r2, r3			 # r4 is y
	muli	r3, r4, BOARD_WIDTH
	sub		r3, r2, r3		 # r3 is x
	
	ldw		r2, 0(sp)
	movi 	r5, 0
	call	SetSnakePixel

	mov		r2, r7 # restore
	mov		r3, r8 # restore
	
SSP_SKIP:
	subi	r3, r3, 1
	addi	r2, r2, 1
	bgt		r3, r0, SSP_LOOP
	
	ldw		r2, 0(sp) #table
	ldw		r3, 4(sp) #size
	ldw		r4, 8(sp)
	ldw		r5, 12(sp)
	ldw		r6, 16(sp)
	ldw		r7, 20(sp)
	ldw		r8, 24(sp)
	ldw		ra, 28(sp)
	addi	sp, sp, 32
	ret
	
# adds to all snake pixels
#AddSnakePixel(table,size)
AddSnakePixels:
	subi	sp, sp, 12
	stw		r2, 0(sp) #table
	stw		r3, 4(sp) #size
	stw		r4, 8(sp)
	
ASP_LOOP:
	ldb		r4, 0(r2)
	# if it is less than 1 dont subtract
	# berry is -1
	ble		r4, r0, ASP_SKIP
	addi	r4, r4, 1
	stb		r4, 0(r2)
ASP_SKIP:
	subi	r3, r3, 1
	addi	r2, r2, 1
	bgt		r3, r0, ASP_LOOP
	
	ldw		r2, 0(sp) #table
	ldw		r3, 4(sp) #size
	ldw		r4, 8(sp)
	addi	sp, sp, 12
	ret
	
#DrawSnakeBoard(board)
DrawSnakeBoard:
	subi	sp, sp, 40
	stw		r2, 0(sp) #board
	stw		r3, 4(sp) #x
	stw		r4, 8(sp) #y
	stw		r5, 12(sp) #width
	stw		r6, 16(sp) #height
	stw		r7, 20(sp) #snake value
	stw		r8, 24(sp) #size
	stw		r9, 28(sp) #size
	stw		r10, 32(sp) #size
	stw		ra, 40(sp) #size

	mov		r10, r2
	movi	r3, 0 #x
	movi	r4, 0 #y
	
	movi	r5, SNAKE_SIZE
	movi	r6, SNAKE_SIZE
	
	movi	r9, BOARD_HEIGHT
DSB_LOOP_Y:
	movi	r8, BOARD_WIDTH
DSB_LOOP_X:
	ldb		r7, 0(r10)
	beq		r7, r0, DSB_NONE
	ble		r7, r0, DSB_BERRY
DSB_SNAKE:
	movia	r2, WHITE
	br		DSB_END_IF
DSB_BERRY:
	movia	r2, RED
	br		DSB_END_IF
DSB_NONE:
	movia	r2, GREEN
DSB_END_IF:
	#ColorRectangleWidth(color, x1,y1,width,height)
	call 	ColorRectangleWidth
	addi	r10, r10, 1
	addi	r3, r3, SNAKE_SIZE
	subi	r8, r8, 1
	bgt		r8, r0, DSB_LOOP_X
	addi	r4, r4, SNAKE_SIZE
	movi	r3, 0
	subi	r9, r9, 1
	bgt		r9, r0, DSB_LOOP_Y
	
	ldw		r2, 0(sp) #board
	ldw		r3, 4(sp) #x
	ldw		r4, 8(sp) #y
	ldw		r5, 12(sp) #width
	ldw		r6, 16(sp) #height
	ldw		r7, 20(sp) #snake value
	ldw		r8, 24(sp) #size
	ldw		r9, 28(sp) #size
	ldw		r10, 32(sp) #size
	ldw		ra, 40(sp) #size
	addi	sp, sp, 40
	ret

ConvertNumToCoord:
	subi	sp, sp, 16
	stw		r4, 0(sp)
	stw		r5, 4(sp)
	stw		r6, 8(sp)
	stw		r7, 12(sp)
	
	movi	r4, BOARD_WIDTH
	movi	r5, BOARD_HEIGHT	
	divu	r6, r2, r4
	divu	r7, r3, r5
	mul		r6, r6, r4
	mul		r7, r7, r5
	sub		r2, r2, r6
	sub		r3, r3, r7

	ldw		r4, 0(sp)
	ldw		r5, 4(sp)
	ldw		r6, 8(sp)
	ldw		r7, 12(sp)
	addi	sp, sp, 16
	ret

DispNewApple:
	subi	sp, sp, 20
	stw		r2, 0(sp)
	stw		r3, 4(sp)
	stw		r4, 8(sp)
	stw		r5, 12(sp)
	stw		ra, 16(sp)
	
	movia	r2, T_LO
	ldw		r2, 0(r2)
	movia	r3, T_HI
	ldw		r3, 0(r3)
	
	call	ConvertNumToCoord
	mov		r4, r3 # y pos
	mov		r3, r2 # x pos
	# set apple
	movia	r2, BOARD
	movi	r5, -1
	call 	SetSnakePixel
	
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)
	ldw		r4, 8(sp)
	ldw		r5, 12(sp)
	ldw		ra, 16(sp)
	addi	sp, sp, 20
	ret

NewApple:
	subi	sp, sp, 36
	stw		ra, 0(sp)
	stw		r2, 4(sp)
	stw		r3, 8(sp)
	stw		r4, 12(sp)
	stw		r5, 16(sp)
	stw		r6, 20(sp)
	stw		r7, 24(sp)
	stw		r8, 28(sp)
	stw		r9, 32(sp)
generate_random_coords:	
	# Get last 
	movia	r7, T_HI
	ldw		r8, 0(r7)
	
	movia	r5, TIMER_SNAP_LO
	movi	r6, 100
	stwio	r6, 0(r5)
	ldwio	r6, 0(r5)
	
	movia	r4, TIMER2_SNAP_LO
	movi	r3, 100
	stwio	r3, 0(r4)
	ldwio	r3, 0(r4)
	srli 	r3, r3, 8
	
	# randomize more for quick subsequent acceses
	xor		r3, r6, r3
	slli    r3, r3, 5         
	srli    r3, r3, 3 
	roli	r3, r3, 2
	add	    r3, r3, r8  
	
	movia	r4, T_LO
	stw		r3, 0(r4)
	mov		r2, r3
	
	movia	r4, TIMER2_SNAP_HI
	movi	r3, 100
	stwio	r3, 0(r4)
	ldwio	r3, 0(r4)
	
	movi	r6, 100
	stwio	r6, 0(r5)
	ldwio	r6, 0(r5)
	
	xor		r3, r6, r3
	roli	r3, r3, 2
	slli    r3, r3, 5         
	srli    r3, r3, 3 
	xor		r3, r6, r3
	add     r3, r3, r8       
		
	movia	r4, T_HI
	stw		r3, 0(r4)
	
    call    ConvertNumToCoord
    
    # Check if the position on the board is occupied
    muli    r8, r3, 40           # Calculate the row offset (40 * y)
    add     r8, r8, r2           # Add the column offset (x)
    movia   r9, BOARD            # Base address of the BOARD array
    add     r8, r8, r9           # Calculate the memory address for BOARD[y * 40 + x]
    ldb     r6, 0(r8)            # Load the value at BOARD[y * 40 + x]
    
	bne     r6, r0, generate_random_coords  # If occupied, repeat the process to generate new coordinates
	
	call	DispNewApple
	
	ldw		ra, 0(sp)
	ldw		r2, 4(sp)
	ldw		r3, 8(sp)
	ldw		r4, 12(sp)
	ldw		r5, 16(sp)
	ldw		r6, 20(sp)
	ldw		r7, 24(sp)
	ldw		r8, 28(sp)
	ldw		r9, 32(sp)
	addi	sp, sp, 36
	ret


# returns 0 if it works
#bool UpdateSnakePosition(board, current_x, current_y)
UpdateSnakePosition:
	subi	sp, sp, 28
	stw		r3, 4(sp)
	stw		r4, 8(sp)
	stw		r5, 12(sp)
	stw		r6, 16(sp)
	stw		r7, 20(sp)
	stw		ra, 24(sp)
	
	movia	r7, SNAKE_DIRECTION
	ldb		r6, 0(r7)
	
CHECK_RIGHT:
	andi	r7, r6, RIGHT
	beq		r7, r0, CHECK_UP
	addi	r3, r3, 1
CHECK_UP:
	andi	r7, r6, UP
	beq		r7, r0, CHECK_LEFT
	addi	r4, r4, -1
CHECK_LEFT:
	andi	r7, r6, LEFT
	beq		r7, r0, CHECK_DOWN
	addi	r3, r3, -1
CHECK_DOWN:
	andi	r7, r6, DOWN
	beq		r7, r0, CHECK_DONE
	addi	r4, r4, 1
CHECK_DONE:
	# check if it is beyond the sides of the screen
	movi	r6, BOARD_WIDTH
	movi	r7, BOARD_HEIGHT
	bge		r3, r6, USP_BAD # if x pos >= max X, dead
	bge		r4, r7, USP_BAD # if y pos >= max y, dead
	blt		r3, r0, USP_BAD # if x pos < 0, dead
	blt		r4, r0, USP_BAD # if y pos < 0, dead

	# back up the address of the board
	# because get snake pixel returns
	mov		r7, r2 
	#GetSnakePixel(table,x,y)
	call 	GetSnakePixel
	# if its yourself, die
	bgt		r2, r0, USP_BAD
	# if its nothing, good
	beq		r2, r0, USP_GOOD
	
	# now this is only berry code
	# if its a berry, add 1 to len
	movia	r6, SNAKE_LENGTH
	ldb		r5, 0(r6)
	addi	r5, r5, 1
	stb		r5, 0(r6)
	
	# back up x value
	mov		r5, r3
	
	# move backed up table position back
	mov		r2, r7
	movia	r3, BOARD_SIZE
	ldw		r3, 0(r3)
	#AddSnakePixel(table,size)
	call	AddSnakePixels
	mov		r3, r5
	
	# add new berry
	call 	NewApple
		
USP_GOOD:
	# move backed up table position back
	mov		r2, r7
	# save new position
	movia	r5,	SNAKE_POS_X
	stb		r3, 0(r5) 
	movia	r5,	SNAKE_POS_Y
	stb		r4, 0(r5) 
	# set new position
	movia	r5, SNAKE_LENGTH
	ldb		r5, 0(r5)
	call	SetSnakePixel
	
	movi	r2, 0
	br		USP_DONE
USP_BAD:
	movi	r2, -1
	
USP_DONE:
	
	ldw		r3, 4(sp)
	ldw		r4, 8(sp)
	ldw		r5, 12(sp)
	ldw		r6, 16(sp)
	ldw		r7, 20(sp)
	ldw		ra, 24(sp)
	addi	sp, sp, 28
	ret
	
#ClearBoard(board, size)
ClearBoard:
	subi	sp, sp, 8
	stw		r2, 0(sp)
	stw		r3, 4(sp)
	
CB_LOOP:
	stb		r0,	0(r2)
	addi	r2, r2, 1
	subi	r3, r3, 1
	bgt		r3, r0, CB_LOOP
	
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)
	addi	sp, sp, 8
	ret

Frame:
	subi	sp, sp, 20
	stw		r2, 0(sp)
	stw		r3, 4(sp)
	stw		r4, 8(sp)
	stw		r5, 12(sp)
	stw		ra, 16(sp)
	
	movia	r2, BOARD
	movia	r3, BOARD_SIZE
	ldw		r3, 0(r3)
	call 	SubtractSnakePixels
	movia	r5, SNAKE_POS_X
	ldb		r3, 0(r5)
	movia	r5, SNAKE_POS_Y
	ldb		r4, 0(r5)
	call	UpdateSnakePosition
	beq		r2, r0, F_NOT_DEAD
	
	# you dieded
	movia	r2, GAME_DONE
	movi	r3, 1
	stb		r3, 0(r2)
	br		F_DONE

F_NOT_DEAD:
	movia	r2, BOARD
	#call 	DrawSnakeBoard
F_DONE:
	ldw		r2, 0(sp)
	ldw		r3, 4(sp)
	ldw		r4, 8(sp)
	ldw		r5, 12(sp)
	ldw		ra, 16(sp)
	addi	sp, sp, 20
	ret

main:
	movia	sp, 0x7FFFFC		# initialize stack pointer
	call	Init				# call hw/sw initialization subroutine

	movia   r2, BLUE
	call 	FillColor
	
game_start:
	

	movia	r2, SNAKE_POS_X
	movi	r3, 20
	stb		r3, 0(r2)
	
	movia	r2, SNAKE_POS_Y
	movi	r3, 15
	stb		r3, 0(r2)

	movia	r2, BOARD
	
	movia	r3, BOARD_SIZE
	ldw		r3, 0(r3)
	call	ClearBoard
	
	movia	r3, SNAKE_LENGTH
	movi	r4, INITIAL_SNAKE_LEN
	stb		r4, 0(r3)
	
	call	NewApple
	call	NewApple
	call	NewApple
	
	call 	DrawSnakeBoard
	
	movi	r10, 10
	movi	r3, 1
	movi	r4, 0 
	movi	r5, 0
#MAIN_LOOP:
#	call    SetSnakePixel
#	addi	r4, r4, 1
#	addi	r3, r3, 1
#	subi	r10, r10, 1
#	bgt		r10, r0, MAIN_LOOP
	
	#checks if gaming is over
main_loop:
	movia	r2, GAME_DONE
	ldb		r2, 0(r2)
	beq		r2, r0, main_loop
	movia	r2, GAME_DONE
	stb		r0, 0(r2)
	br 		game_start
	
	
.data

# BOARD_WIDTH = 40
# BOARD_HEIGHT = 30
BOARD: .fill 40*30, 1, 0
BOARD_SIZE: .word 1200

#     2
#     |
# 4 --+-- 1
#     |
#     8
.skip 3
SNAKE_DIRECTION: 	.byte 1 #start on the right
.skip 3
SNAKE_POS_X:	 	.byte 20
.skip 3
SNAKE_POS_Y:	 	.byte 15
.skip 3
SNAKE_LENGTH:		.byte 3	
.skip 3
GAME_DONE:			.byte 0
T_LO:	.skip	4
T_HI:	.skip	4
