package rankmerge

import java.nio.ByteBuffer
import java.math.{BigDecimal => BD, RoundingMode}
import java.util.Arrays

/** Deterministic one-sided compactor. All keys are ordered signed longs.
  * Accumulators are mutable, not thread-safe. merge changes only its receiver.
  * Keys must use the same encoding across every leaf of a computation.
  */
final class RankSketch(val accuracy: Int) extends Serializable {
  import RankSketch._
  require(accuracy > 0, "accuracy must be positive")
  private var n = 0L
  private var err = 0L
  private var lo = Long.MaxValue
  private var hi = Long.MinValue
  private var bins = new Array[Array[Long]](1)
  private var used = new Array[Int](1)
  @transient private var scratch: Array[Long] = _
  def count: Long = n
  def deficit: Long = err
  def retained: Long = used.foldLeft(0L)(_+_)
  def serializedSize: Long = 44L + 4L*used.length + 8L*retained
  def addDouble(x: Double): Unit = addKey(encodeDouble(x))
  def addKey(x: Long): Unit = {
    if (n == Long.MaxValue) throw new ArithmeticException("observation count overflow")
    n += 1
    if (x < lo) lo = x
    if (x > hi) hi = x
    push(0,x)
  }
  private def ensure(h: Int): Unit = {
    if (h >= used.length) {
      require(h < 63, "level overflow")
      val tmp = new Array[Array[Long]](h+1)
      System.arraycopy(bins,0,tmp,0,bins.length)
      bins = tmp
      used = Arrays.copyOf(used,h+1)
    }
    if (bins(h)==null) bins(h)=new Array[Long](math.min(8L,capacity(accuracy,h)).toInt)
  }
  private def push(h: Int,x: Long): Unit = {
    if (h>=used.length || bins(h)==null) ensure(h)
    val m=used(h)
    val a=bins(h)
    if (m!=0 && a(m-1)==x) { // exact carry for adjacent duplicates
      used(h)=m-1
      push(h+1,x)
    } else {
      a(m)=x
      used(h)=m+1
      if (m+1==a.length) {
        val k=capacity(accuracy,h)
        if (m+1==k) compact(h,a)
        else {
          val size=math.min(k, math.min(2L*a.length,Int.MaxValue.toLong-8))
          require(size>a.length, "a level exceeds JVM array limits")
          bins(h)=Arrays.copyOf(a,size.toInt)
        }
      }
    }
  }
  private def sorted(a: Array[Long],m: Int): Unit = {
    if(m>64 && (scratch==null || scratch.length<m)) scratch=new Array[Long](m)
    RankSketch.sort(a,0,m,scratch)
  }
  private def compact(h: Int, a: Array[Long]): Unit = {
    val m=a.length
    sorted(a,m)
    used(h)=0
    var loss=false
    var i=0
    while(i<m) {
      if (a(i)!=a(i+1)) loss=true
      push(h+1,a(i+1))
      i+=2
    }
    if(loss) err=Math.addExact(err,1L<<h)
  }
  def merge(that: RankSketch): RankSketch = {
    require(this ne that, "cannot merge accumulator with itself")
    require(accuracy==that.accuracy, "incompatible accuracy")
    val nn=Math.addExact(n,that.n)
    err=Math.addExact(err,that.err)
    if(that.lo<lo) lo=that.lo
    if(that.hi>hi) hi=that.hi
    n=nn
    var h=0
    while(h<that.used.length) {
      var i=0
      while(i<that.used(h)) { push(h,that.bins(h)(i)); i+=1 }
      h+=1
    }
    this
  }
  /** Exact weighted prefix for tests or rank queries. The true prefix lies in [r,r+deficit]. */
  def lowerCount(x: Long): Long = {
    var ans=0L
    var h=0
    while(h<used.length) {
      var i=0
      while(i<used(h)) { if(bins(h)(i)<=x) ans+=(1L<<h); i+=1 }
      h+=1
    }
    ans
  }
  def quantiles(ps: Array[Double]): Array[Double] = keys(ps).map(decodeDouble)
  /** Empty sketch -> empty array. Queries never mutate the retained sequence. */
  def keys(ps: Array[Double]): Array[Long] = {
    require(ps.forall(p=>p>=0 && p<=1), "probabilities must lie in [0,1]")
    if(n==0 || ps.isEmpty) return Array.empty[Long]
    val out=new Array[Long](ps.length)
    val targets=new Array[Long](ps.length)
    val half=BD.valueOf(err).divide(BD.valueOf(2))
    val size=BD.valueOf(n)
    var i=0
    while(i<ps.length) {
      val p=ps(i)
      val r=new BD(p).multiply(size).subtract(half).setScale(0,RoundingMode.CEILING).longValueExact()
      if(p==1.0) out(i)=hi
      else if(r<=0 || p==0.0) out(i)=lo
      else targets(i)=r
      i+=1
    }
    val ix=targets.indices.filter(j=>targets(j)>0).toArray.sortBy(j=>targets(j))
    if(ix.isEmpty) return out
    val runs=new Array[Array[Long]](used.length)
    val pos=new Array[Int](used.length)
    val q=new java.util.PriorityQueue[Integer](used.length,new java.util.Comparator[Integer] {
      def compare(i: Integer,j: Integer): Int =
        java.lang.Long.compare(runs(i)(pos(i)),runs(j)(pos(j)))
    })
    var h=0
    while(h<used.length) {
      if(used(h)>0) {
        val run=Arrays.copyOf(bins(h),used(h))
        sorted(run,run.length)
        runs(h)=run
        q.add(h)
      }
      h+=1
    }
    var seen=0L
    i=0
    while(i<ix.length) {
      val j=q.remove().intValue
      seen+=1L<<j
      val v=runs(j)(pos(j))
      while(i<ix.length && targets(ix(i))<=seen) { out(ix(i))=v; i+=1 }
      pos(j)+=1
      if(pos(j)<used(j)) q.add(j)
    }
    out
  }
  def toBytes: Array[Byte] = {
    require(serializedSize<=Int.MaxValue-8L,"state exceeds JVM array limits")
    val buf=ByteBuffer.allocate(serializedSize.toInt)
    buf.putInt(Magic).putInt(accuracy).putLong(n).putLong(err).putLong(lo).putLong(hi).putInt(used.length)
    var h=0
    while(h<used.length) {
      val m=used(h)
      buf.putInt(m)
      if(m>0) {
        buf.asLongBuffer().put(bins(h),0,m)
        buf.position(buf.position()+8*m)
      }
      h+=1
    }
    buf.array()
  }
}
object RankSketch {
  private val Magic=0x524d5101 // RMQ, version 1
  def encodeDouble(v: Double): Long = {
    val x=java.lang.Double.doubleToLongBits(v)
    x ^ ((x>>63) & Long.MaxValue)
  }
  def decodeDouble(x: Long): Double =
    java.lang.Double.longBitsToDouble(x ^ ((x>>63) & Long.MaxValue))

  // The first six levels spend 3/(2A). Later groups spend 1/(2A(r+1)(r+2)).
  def capacity(accuracy: Int,h: Int): Long = {
    val a=math.max(accuracy,2).toLong
    if (h<6) 4L*a
    else {
      val r=29-Integer.numberOfLeadingZeros(h-2)
      2L*a*(4L<<r)*(r+1)*(r+2)
    }
  }
  // Guaranteed O(m log m), including on adversarially ordered input.
  // Platform sort is confined to blocks of at most 64 keys.
  private def sort(a: Array[Long],l: Int,r: Int,t: Array[Long]): Unit = {
    if(r-l<=64) Arrays.sort(a,l,r)
    else {
      val m=(l+r)>>>1
      sort(a,l,m,t); sort(a,m,r,t)
      if(a(m-1)>a(m)){
        System.arraycopy(a,l,t,l,m-l)
        var i=l; var j=m; var o=l
        while(i<m && j<r){
          if(t(i)<=a(j)){ a(o)=t(i); i+=1 } else { a(o)=a(j); j+=1 }
          o+=1
        }
        if(i<m) System.arraycopy(t,i,a,o,m-i)
      }
    }
  }
  /** Decode trusted internal Spark states. Reject impossible lengths, weights or budgets. */
  def fromBytes(data: Array[Byte]): RankSketch = {
    val b=ByteBuffer.wrap(data)
    require(data.length>=48 && b.getInt()==Magic,"invalid RankSketch header")
    val x=new RankSketch(b.getInt())
    x.n=b.getLong(); x.err=b.getLong(); x.lo=b.getLong(); x.hi=b.getLong()
    val levels=b.getInt()
    require(levels>=1 && levels<=63 && x.n>=0 && x.err>=0 && x.err<=x.n)
    require(BigInt(x.err)*math.max(x.accuracy,2)<=BigInt(x.n)*2,"bad error budget")
    x.used=new Array[Int](levels)
    x.bins=new Array[Array[Long]](levels)
    var total=0L
    var h=0
    while(h<levels) {
      require(b.remaining()>=4)
      val m=b.getInt()
      val k=capacity(x.accuracy,h)
      require(m>=0 && m<k && m<=b.remaining()/8 && m<=((x.n-total)>>>h))
      total+=(m.toLong<<h)
      if(m>0) {
        val a=new Array[Long](math.min(k,math.max(8L,m+1L)).toInt)
        b.asLongBuffer().get(a,0,m)
        b.position(b.position()+8*m)
        x.bins(h)=a
        x.used(h)=m
      }
      h+=1
    }
    require(total==x.n && b.remaining()==0 && (x.n==0 || x.lo<=x.hi))
    x
  }
}
