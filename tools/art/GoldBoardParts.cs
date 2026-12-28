using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

// 확정 명식판의 복원 그림에서 부품을 분리한다. 배경 제거는 바깥에서 짙은 윤곽선까지 진행한다.
public static class GoldBoardParts
{
    public static void Extract(string source, string output, int x, int y, int w, int h, bool glyph, bool circle)
    {
        using (var src = new Bitmap(source))
        using (var part = src.Clone(new Rectangle(x,y,w,h), PixelFormat.Format32bppArgb))
        {
            bool[,] keep = new bool[w,h];
            if (glyph)
            {
                for(int j=0;j<h;j++) for(int i=0;i<w;i++)
                {
                    Color c=part.GetPixel(i,j);
                    if(c.R>180 && c.G>170 && c.B>135)
                        for(int dy=-2;dy<=2;dy++) for(int dx=-2;dx<=2;dx++)
                            if(i+dx>=0 && i+dx<w && j+dy>=0 && j+dy<h && dx*dx+dy*dy<=5) keep[i+dx,j+dy]=true;
                }
            }
            else if(circle)
            {
                for(int j=0;j<h;j++) for(int i=0;i<w;i++)
                { double a=(i+.5-w/2.0)/(w/2.0-2),b=(j+.5-h/2.0)/(h/2.0-2);keep[i,j]=a*a+b*b<=1; }
            }
            else
            {
                string name=Path.GetFileName(output);
                double radius=name.StartsWith("tile-")?32:(h-6)/2.0;
                for(int j=0;j<h;j++)for(int i=0;i<w;i++)
                {
                    double px=i+.5,py=j+.5;
                    double cx=Math.Max(3+radius,Math.Min(w-3-radius,px));
                    double cy=Math.Max(3+radius,Math.Min(h-3-radius,py));
                    keep[i,j]=px>=3 && px<=w-3 && py>=3 && py<=h-3 && (px-cx)*(px-cx)+(py-cy)*(py-cy)<=radius*radius;
                }
            }
            for(int j=0;j<h;j++)for(int i=0;i<w;i++) if(!keep[i,j])part.SetPixel(i,j,Color.Transparent);
            // 좌표가 바뀌지 않도록 원래 자르기 영역과 사방 6px 여백을 함께 기록한다.
            using(var dst=new Bitmap(w+12,h+12))
            using(var g=Graphics.FromImage(dst)){g.DrawImageUnscaled(part,6,6);dst.Save(output,ImageFormat.Png);}
        }
    }

    public static void Overview(string dir,string output)
    {
        string[] files=Directory.GetFiles(dir,"*.png");Array.Sort(files,StringComparer.Ordinal);
        int cols=4, cellW=330,cellH=240,rows=(files.Length+cols-1)/cols;
        using(var b=new Bitmap(cols*cellW,rows*cellH))using(var g=Graphics.FromImage(b))using(var f=new Font("Malgun Gothic",13))
        {
            g.Clear(Color.FromArgb(44,48,55));g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            for(int k=0;k<files.Length;k++)using(var im=new Bitmap(files[k]))
            {
                int x=k%cols*cellW,y=k/cols*cellH;
                for(int yy=0;yy<200;yy+=16)for(int xx=0;xx<cellW;xx+=16)
                    using(var br=new SolidBrush(((xx/16+yy/16)%2==0)?Color.FromArgb(70,74,80):Color.FromArgb(85,89,95)))g.FillRectangle(br,x+xx,y+yy,16,16);
                float s=Math.Min((cellW-20f)/im.Width,190f/im.Height);
                g.DrawImage(im,x+(cellW-im.Width*s)/2,y+(196-im.Height*s)/2,im.Width*s,im.Height*s);
                g.DrawString(Path.GetFileName(files[k]),f,Brushes.White,x+10,y+205);
            }
            b.Save(output,ImageFormat.Png);
        }
    }
}
