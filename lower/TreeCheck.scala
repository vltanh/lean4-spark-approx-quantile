import org.apache.spark.TaskContext
import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.catalyst.util.QuantileSummaries
import org.apache.spark.sql.catalyst.expressions.aggregate.ApproximatePercentile.{PercentileDigest, PercentileDigestSerializer}

// A one-column, non-null RDD analogue of Spark v3.5.5 StatFunctions.multipleApproxQuantiles.
// The public API discards the summary. We retain it to inspect its size.
object TreeCheck {
  type Q = QuantileSummaries
  var incoming = 0L
  var inputTuples = 0L
  var merges = 0
  def combine(a: Q, b: Q): Q = {
    val x = a.compress()
    val y = b.compress()
    if(TaskContext.get() == null) {
      merges += 1
      incoming += y.sampled.length
      inputTuples += x.sampled.length+y.sampled.length
    }
    x.merge(y)
  }
  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder.appName("Spark quantile retention").getOrCreate()
    spark.sparkContext.setLogLevel("ERROR")
    val p=args.headOption.map(_.toInt).getOrElse(256)
    val b=5000
    val n=b*p
    val eps=1.0/(2*b)
    val data=spark.sparkContext.parallelize(0 until p,p).flatMap(i=>(0 until b).iterator.map(j=>(p*j+i).toDouble))
    val root=data.treeAggregate(new QuantileSummaries(QuantileSummaries.defaultCompressThreshold,eps))(
       (q,x)=>q.insert(x), (x,y)=>combine(x,y))
    require(root.count==n && root.sampled.length >= (b-2)*p+2 && merges==math.sqrt(p).toInt)
    val middle=root.sampled.iterator.filter(x=>x.value>=p && x.value<n-p)
    require(middle.count(t=>t.g==1 && t.delta==p-1)==(b-2)*p)
    val bytes = new PercentileDigestSerializer().serialize(new PercentileDigest(root)).length
    println(s"TREE Spark ${spark.version} P=$p b=$b N=$n driverCalls=$merges incoming=$incoming inputTuples=$inputTuples retained=${root.sampled.length} digestBytes=$bytes")
    import spark.implicits._
    val x = data.toDF("v").stat.approxQuantile("v", Array(0.5), eps)(0)
    val y = root.query(0.5).get
    require(Seq(x,y).forall(v=>math.abs(v+1-n/2)<=eps*n+1))
    println(s"TREE median publicAPI=$x instrumented=$y")
    spark.stop()
  }
}
