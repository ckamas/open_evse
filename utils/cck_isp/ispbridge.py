# Holds the Mega's port open (one reset only) and exposes it as a pty for avrdude.
# Usage: python3 ispbridge.py /dev/ttyACM0 <pty-link> &   then: avrdude -c stk500v1 -b 19200 -P <pty-link> ...
import os,sys,pty,tty,termios,select,time
port,link=sys.argv[1],sys.argv[2]
fd=os.open(port,os.O_RDWR|os.O_NOCTTY|os.O_NONBLOCK)
a=termios.tcgetattr(fd)
a[0]=0;a[1]=0;a[2]=termios.CS8|termios.CREAD|termios.CLOCAL;a[3]=0;a[4]=a[5]=termios.B19200
termios.tcsetattr(fd,termios.TCSANOW,a)
time.sleep(4); termios.tcflush(fd,termios.TCIOFLUSH)
m,s=pty.openpty(); tty.setraw(s)
if os.path.islink(link): os.unlink(link)
os.symlink(os.ttyname(s),link)
while True:
    for r in select.select([fd,m],[],[])[0]:
        data=os.read(r,4096); out=m if r==fd else fd
        while data:
            select.select([],[out],[]); data=data[os.write(out,data):]
