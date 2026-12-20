import org.apache.spark.sql.catalyst.expressions.aggregate.ApproximatePercentile.PercentileDigest
import org.apache.spark.sql.catalyst.util.QuantileSummaries
import rankmerge.RankSketch

/** Print complete Spark roots, then deterministic RankMerge prefix and query results. */
object Cross {
  def stock(b: Int, chain: Boolean, n: Int): Unit = {
    var reads = 0L
    def build(size: Int): QuantileSummaries = {
      if (size == 1) {
        val d = new PercentileDigest(1.0 / (2*b))
        d.add(0.0)
        for (_ <- 0 until b-2) d.add(1.0)
        d.add(2.0)
        d.quantileSummaries
      } else {
        val last = if (chain) 1 else size/2
        val x = build(size-last)
        val y = build(last)
        reads += x.sampled.length + y.sampled.length
        x.merge(y)
      }
    }
    val out = build(n).sampled
    val entries = out.iterator.flatMap(e => Iterator(e.value.toLong,e.g,e.delta))
    println((Iterator[Long](b,n,reads,out.length) ++ entries).mkString(","))
  }

  def sample(kind: Int, i: Int): Long =
    if (kind == 0) (i*73+17)%251
    else if (kind == 1) (i/3+i*i/40)%11
    else 17

  def batch(a: Int, kind: Int, start: Int, h: Int): RankSketch = {
    if (h == 0) {
      val s = new RankSketch(a)
      s.addKey(sample(kind,start))
      s
    } else batch(a,kind,start,h-1).merge(batch(a,kind,start+(1 << (h-1)),h-1))
  }

  def main(args: Array[String]): Unit = {
    for (b <- Seq(4,8,50); chain <- Seq(false,true); h <- Seq(1,2,4))
      stock(b,chain,1 << h)
    for (a <- Seq(1,2,3,10); kind <- 0 to 2; h <- Seq(3,6,9)) {
      val s = batch(a,kind,0,h)
      val ranks = (0 to 251).map(x => s.lowerCount(x))
      val answers = s.keys(Array.tabulate(17)(i => i/16.0))
      println((Seq[Long](a,kind,h,s.count,s.deficit,s.retained) ++ ranks ++ answers).mkString(","))
    }
  }
}
