import org.apache.spark.sql.catalyst.util.QuantileSummaries
import org.apache.spark.sql.catalyst.expressions.aggregate.ApproximatePercentile.{PercentileDigest, PercentileDigestSerializer}

object MergeProbe {
  type Q = QuantileSummaries
  def probe(p: Int, b: Int, m: Int, kind: String, order: String): Unit = {
    val n = b*m*p
    val eps = 1.0/(2*b)
    val random = new java.util.Random(20261219L)
    var read = 0L
    val enc = new PercentileDigestSerializer
    def leaf(i: Int): Q = {
      val digest = new PercentileDigest(eps)
      var j = 0
      while (j < m*b) {
        val x = kind match {
          case "striped" => (j*p+i).toDouble
          case "random" => random.nextDouble()
          case "separated" => (i*m*b+j).toDouble
          case "three" => if(j==0) 0.0 else if(j==m*b-1) 2.0 else 1.0
        }
        digest.add(x)
        j+=1
      }
      val q = digest.quantileSummaries
      require(q.count == m*b)
      if(m==1) require(q.sampled.forall(t => t.g==1 && t.delta==0))
      q
    }
    def join(a: Q, d: Q): Q = {
      read += a.sampled.length+d.sampled.length
      val x = a.merge(d)
      val r = x.count/(b*m)
      require(x.count == a.count+d.count && (2*eps*x.count)==(r*m).toDouble)
      if(kind=="striped" || kind=="three") {
        require(x.sampled.length.toLong*m >= (b*m-2-m)*r+1)
        if(m==1) require(x.sampled.length>=(b-2)*r+2)
      }
      x
    }
    def chain(from: Int, step: Int, len: Int): Q =
      (1 until len).foldLeft(leaf(from))((acc,k)=>join(acc,leaf(from+k*step)))
    def binary(start: Int,len: Int): Q =
      if(len==1) leaf(start) else join(binary(start,len/2),binary(start+len/2,len-len/2))
    val q = order match {
      case "binary" => binary(0,p)
      case "chain" => chain(0,1,p)
      case "two-level" =>
        val k = math.sqrt(p).toInt
        require(k*k==p && k>=3)
        (1 until k).foldLeft(chain(0,k,k))((acc,i)=>join(acc,chain(i,k,k)))
    }
    val s = q.sampled.length
    require(q.count == n && q.sampled.iterator.map(_.g).sum == n)
    if(kind=="striped" && m==1) {
      val middle = q.sampled.iterator.filter(x=>x.value>=p && x.value<n-p).toArray
      require(middle.length==(b-2)*p && middle.forall(t=>t.g==1 && t.delta==p-1))
    }
    val bytes = enc.serialize(new PercentileDigest(q)).length
    require(bytes==24L*(s+1))
    println(Seq(org.apache.spark.SPARK_VERSION,kind,order,p,b,m,n,s,read,bytes,n*8L).mkString(","))
  }
  def main(args: Array[String]): Unit = {
    println("spark,data,schedule,P,b,m,N,samples,merge_input_tuples,serialized_bytes,raw_double_bytes")
    for(p <- Seq(16,64,256,1024); kind <- Seq("striped","random","separated"); order <- Seq("chain","binary","two-level")) probe(p,50,1,kind,order)
    for(kind <- Seq("striped","random","three"); order <- Seq("binary","two-level")) probe(256,5000,1,kind,order)
    for(m <- Seq(2,10,100,1250); kind <- Seq("striped","random")) probe(16,50,m,kind,"binary")
    for(b <- Seq(16,64,256,1024)) probe(b,b,1,"striped","binary")
  }
}
