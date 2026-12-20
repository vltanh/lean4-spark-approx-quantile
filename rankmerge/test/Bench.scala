package rankmerge
import org.apache.spark.sql.catalyst.expressions.aggregate.ApproximatePercentile.{PercentileDigest,PercentileDigestSerializer}
import java.util.Arrays
/** Local JVM comparison. CSV values in nanoseconds, ranks and bytes, never modeled times. */
object Bench {
  val targets=Array(0.0,0.001,0.01,0.05,0.25,0.5,0.75,0.9,0.95,0.99,0.999,1.0)
  val codec=new PercentileDigestSerializer
  final case class Case(kind:String,order:String,p:Int,s:Int,a:Int) {
    val n=p*s
    def data: Array[Array[Double]] = {
      val r=new java.util.Random(20261219L)
      Array.tabulate(p,s){(i,j)=>kind match {
        case "iid" => r.nextDouble()
        case "cyclic" => (j*p+i).toDouble
        case "ranges" => (i*s+j).toDouble
        case "ties" => if(j==0) 0.0 else if(j==s-1) 2.0 else 1.0
        case "skew" => if(r.nextDouble()<.85) 0.0 else math.exp(2*r.nextGaussian())
      }}
    }
  }
  def edge(a:Array[Double],x:Double,upper:Boolean):Int={
    var l=0; var r=a.length
    while(l<r){val m=(l+r)>>>1; if(a(m)<x || (upper && a(m)==x)) l=m+1 else r=m}
    l
  }
  def measure(c:Case,raw:Array[Array[Double]],truth:Array[Double],ours:Boolean,rep:Int):Unit={
    val g=new Array[PercentileDigest](c.p)
    val r=new Array[RankSketch](c.p)
    var i=0
    var reads=0L
    var maxState=0L
    var leafBytes=0L
    def join(x:Int,y:Int):Int={
      if(ours){
        reads+=r(x).retained+r(y).retained
        r(x).merge(r(y))
        maxState=math.max(maxState,r(x).retained)
        r(y)=null
      } else {
        reads+=g(x).quantileSummaries.sampled.length+g(y).quantileSummaries.sampled.length
        g(x).merge(g(y))
        maxState=math.max(maxState,g(x).quantileSummaries.sampled.length)
        g(y)=null
      }
      x
    }
    def balanced(l:Int,m:Int):Int = if(m==1) l else join(balanced(l,m/2),balanced(l+m/2,m-m/2))
    def chain(start:Int,step:Int,len:Int):Int = {
      var j=1
      while(j<len){join(start,start+step*j);j+=1}
      start
    }
    val start=System.nanoTime()
    while(i<c.p){
      val xs=raw(i)
      var j=0
      if(ours){
        val d=new RankSketch(c.a)
        while(j<xs.length){d.addDouble(xs(j));j+=1}
        r(i)=d
        maxState=math.max(maxState,d.retained)
        leafBytes+=d.serializedSize
      } else {
        val d=new PercentileDigest(1.0/c.a)
        while(j<xs.length){d.add(xs(j));j+=1}
        val z=d.quantileSummaries.sampled.length
        maxState=math.max(maxState,z.toLong)
        leafBytes+=24L+24L*z
        g(i)=d
      }
      i+=1
    }
    val built=System.nanoTime()
    c.order match {
      case "seq"=>chain(0,1,c.p)
      case "balanced"=>balanced(0,c.p)
      case "two"=>val k=math.sqrt(c.p).toInt;require(k*k==c.p)
        i=0;while(i<k){chain(i,k,k);i+=1};chain(0,1,k)
    }
    val merged=System.nanoTime()
    val result=if(ours)r(0).quantiles(targets) else g(0).getPercentiles(targets).toArray
    val queried=System.nanoTime()
    val bytes=if(ours)r(0).toBytes else codec.serialize(g(0))
    val encoded=System.nanoTime()
    val samples=if(ours) r(0).retained else g(0).quantileSummaries.sampled.length.toLong
    val err=if(ours)r(0).deficit else -1L
    var maxMiss=0.0
    var violations=0
    i=0
    while(i<targets.length) {
      val p=targets(i)
      val l=edge(truth,result(i),false)+1
      val u=edge(truth,result(i),true)
      require(u>=l)
      maxMiss=math.max(maxMiss,math.max(l-p*c.n,p*c.n-u))
      if(l>math.ceil((p+1.0/c.a)*c.n)||u<math.floor((p-1.0/c.a)*c.n))violations+=1
      i+=1
    }
    if(ours) {
      require(violations==0 && err*c.a<=2L*c.n)
      require(Arrays.equals(RankSketch.fromBytes(bytes).quantiles(targets),result))
    }
    if(rep>=0) println(Seq(org.apache.spark.SPARK_VERSION,c.kind,c.order,c.p,c.s,c.a,c.n,rep,if(ours)"rankmerge" else "spark",
      built-start,merged-built,queried-merged,queried-start,encoded-queried,samples,maxState,bytes.length,leafBytes,reads,err,maxMiss,violations).mkString(","))
  }
  def main(args:Array[String]):Unit={
    val reps=args.headOption.map(_.toInt).getOrElse(5)
    println("spark,kind,order,P,s,A,N,rep,method,build_ns,merge_ns,query_ns,total_ns,serialize_ns,samples,peak_single_samples,root_bytes,total_leaf_bytes,merge_inputs,deficit,max_rank_distance,violations")
    val cases=Seq(
      Case("iid","balanced",256,5000,10000),Case("cyclic","balanced",256,5000,10000),
      Case("iid","two",256,5000,10000),Case("iid","seq",64,5000,10000),
      Case("iid","balanced",256,5001,10000),Case("ties","balanced",256,5000,10000),
      Case("ranges","balanced",256,5000,10000),Case("skew","balanced",64,12345,10000),
      Case("iid","balanced",16,80000,1000),Case("iid","balanced",4,320000,100),
      Case("iid","balanced",1,1280000,100),Case("iid","balanced",1,1280000,10000),
      Case("iid","seq",256,50,100),Case("iid","seq",512,50,100),
      Case("iid","seq",1024,50,100),Case("ranges","seq",1024,50,100))
    def run(c:Case,warm:Boolean):Unit={
      val raw=c.data
      val truth=raw.flatten
      Arrays.sort(truth)
      val count=if(warm) 3 else reps
      var rep=0
      while(rep<count) {
        val first=(rep%2==0)
        measure(c,raw,truth,first,if(warm) -1 else rep)
        measure(c,raw,truth,!first,if(warm) -1 else rep)
        rep+=1
      }
    }
    run(Case("iid","balanced",32,5000,1000),true)
    run(Case("iid","seq",128,50,100),true)
    run(Case("cyclic","two",16,5000,10000),true)
    cases.foreach(c=>run(c,false))
  }
}
