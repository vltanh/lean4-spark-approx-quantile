package rankmerge
import java.util.{Random,Arrays}
import java.math.{BigDecimal => BD,RoundingMode}

object Validate {
  private var checked=0L; private var states=0L; private var prefixes=0L
  private val rng=new Random(60531L)
  private def fail(f: => Unit):Unit={
    var caught=false
    try f catch { case _:IllegalArgumentException | _:ArithmeticException=>caught=true }
    require(caught)
  }
  private def verify(sk:RankSketch,input:Array[Long],dense:Boolean=true):Unit={
    val n=input.length
    val a=sk.accuracy
    require(sk.count==n && sk.deficit*a<=2L*n)
    val raw=sk.toBytes
    val echo=RankSketch.fromBytes(raw)
    require(Arrays.equals(raw,echo.toBytes))
    states+=1
    if(n==0){require(echo.keys(Array(.5)).isEmpty);return}
    val truth=input.sorted
    if(dense) {
      var i=0
      while(i<n){
        val y=truth(i)
        while(i<n && truth(i)==y) i+=1
        val lower=sk.lowerCount(y)
        require(lower<=i && i<=lower+sk.deficit)
        prefixes+=1
      }
    }
    val probs=if(dense && n<=1500)(0 to 2*n).map(_.toDouble/(2*n)).toArray else
      Array(1.0,0.0,.001,.99,.999,.02,.5,.5)++Array.fill(100)(rng.nextDouble())
    val vs=echo.keys(probs)
    require(Arrays.equals(vs,sk.keys(probs)) && Arrays.equals(raw,sk.toBytes))
    var j=0
    while(j<vs.length) {
      val x=vs(j)
      val p=probs(j)
      def edge(upper:Boolean):Int={
        var l=0;var r=n
        while(l<r){val m=(l+r)>>>1;if(truth(m)<x || (upper&&truth(m)==x))l=m+1 else r=m}
        l
      }
      val l=edge(false)+1;val u=edge(true)
      val ta=new BD(p).multiply(BD.valueOf(n)).multiply(BD.valueOf(a))
      val low=ta.subtract(BD.valueOf(n)).divide(BD.valueOf(a),0,RoundingMode.FLOOR).intValueExact()
      val high=ta.add(BD.valueOf(n)).divide(BD.valueOf(a),0,RoundingMode.CEILING).intValueExact()
      require(l<=u && l<=high && u>=low, s"n=$n A=$a p=$p x=$x [$l,$u] vs [$low,$high]")
      if(p==0)require(x==truth.head)
      if(p==1)require(x==truth.last)
      j+=1;checked+=1
    }
  }
  private def make(a:Int,xs:Array[Long]):RankSketch={val z=new RankSketch(a);xs.foreach(z.addKey);z}
  private def exercise(xs:Array[Long],a:Int,leaves:Int,deep:Boolean):Unit={
    var work=Vector.tabulate(leaves){k=>
      val x=xs.slice(k*xs.length/leaves,(k+1)*xs.length/leaves)
      (make(a,x),x)
    }
    while(work.size>1) {
      val i=rng.nextInt(work.size);val(x,xs1)=work(i);work=work.patch(i,Nil,1)
      val j=rng.nextInt(work.size);val(y,ys)=work(j);work=work.patch(j,Nil,1)
      val before=y.toBytes
      val z=RankSketch.fromBytes(x.toBytes).merge(y)
      require(Arrays.equals(before,y.toBytes))
      val both=xs1++ys
      if(deep && rng.nextInt(4)==0)verify(z,both)
      work=work:+((z,both))
    }
    verify(work.head._1,xs,deep)
  }
  def main(args:Array[String]):Unit={
    val sorted=Array(Double.NegativeInfinity,-9.0,-java.lang.Double.MIN_VALUE,-0.0,0.0,java.lang.Double.MIN_VALUE,9.0,Double.PositiveInfinity,Double.NaN)
    val keys=sorted.map(RankSketch.encodeDouble)
    require(Arrays.equals(keys,keys.sorted) && Arrays.equals(sorted,keys.map(RankSketch.decodeDouble)))
    verify(new RankSketch(10),Array.empty[Long])
    for(a<-Seq(1,2,3,11,100,Int.MaxValue);n<-0 to 9;mask<-0 until (1<<n)){
      val xs=Array.tabulate(n)(j=>((mask>>>j)&1).toLong)
      verify(make(a,xs),xs)
    }
    for(rep<-0 until 320) {
      val n=rng.nextInt(670)+1
      val a=Array(1,2,3,5,11,30,10000)(rep%7)
      val x=Array.tabulate(n)(i=>rep%5 match {
        case 0=>rng.nextLong()
        case 1=>rng.nextInt(12).toLong
        case 2=>keys(rng.nextInt(keys.length))
        case 3=>i.toLong
        case _=>Long.MaxValue-i
      })
      exercise(x,a,2+rng.nextInt(30),true)
    }
    for(a<-Seq(1,2,7,50,10000)) {
      exercise(Array.fill(280013)(rng.nextLong()),a,43,false)
      exercise(Array.tabulate(100003)(i=>if(i%2==0)i.toLong else -i.toLong),a,37,false)
    }
    val big=make(100,Array(42L))
    for(i<-1 to 62){big.merge(RankSketch.fromBytes(big.toBytes));require(big.count==(1L<<i) && big.retained==1)}
    require(big.keys(Array(0.0,.7,1.0)).forall(_==42L))
    fail(big.merge(RankSketch.fromBytes(big.toBytes)))
    fail(new RankSketch(0));fail(big.merge(big));fail(big.merge(new RankSketch(10)))
    fail(big.keys(Array(Double.NaN)));fail(big.keys(Array(-.01)))
    fail(RankSketch.fromBytes(big.toBytes.dropRight(1)))
    fail(RankSketch.fromBytes(Array.fill(80)(0.toByte)))
    println(s"PASS states=$states prefix_checks=$prefixes rank_checks=$checked count_2pow62=true")
  }
}
