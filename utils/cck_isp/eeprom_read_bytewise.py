# Byte-exact EEPROM read via ArduinoISP universal command (read only).
# Usage (with ispbridge.py running): python3 eeprom_read_bytewise.py <pty-link> <out.bin>
import os,sys,select,tty
fd=os.open(sys.argv[1],os.O_RDWR|os.O_NOCTTY); tty.setraw(fd)
def xfer(cmd,n):
    os.write(fd,bytes(cmd)); out=b''
    while len(out)<n:
        if not select.select([fd],[],[],5)[0]: sys.exit('timeout')
        out+=os.read(fd,n-len(out))
    assert out[0]==0x14 and out[-1]==0x10, out
    return out
xfer([0x30,0x20],2); xfer([0x50,0x20],2)
sig=bytes(xfer([0x56,0x30,0,i,0,0x20],3)[1] for i in range(3)); assert sig==bytes([0x1e,0x95,0x0f]),sig
d=bytes(xfer([0x56,0xA0,a>>8,a&255,0,0x20],3)[1] for a in range(1024))
xfer([0x51,0x20],2)
open(sys.argv[2],'wb').write(d)
