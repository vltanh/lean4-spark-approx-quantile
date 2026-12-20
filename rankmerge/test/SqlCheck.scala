package rankmerge

import org.apache.spark.sql.SparkSession
import java.util.Arrays

/** Two worker threads, one cached input for both engines. Timed actions include scheduling and shuffle. */
object SqlCheck {
  def main(args:Array[String]):Unit={
    val reps=args.headOption.map(_.toInt).getOrElse(3)
    val spark=SparkSession.builder().appName("RankMerge SQL tests").getOrCreate()
    spark.sparkContext.setLogLevel("ERROR")
    try {
      def one(sql:String)=spark.sql(sql).collect()(0)
      val j=one("select rank_percentile(v, 0.5), rank_percentile(v, array(1D,0D,0.5D,0.5D)) from values (1),(2),(3),(null) as t(v)")
      require(j.getInt(0)==2 && j.getSeq[Int](1)==Seq(3,1,2,2))
      require(one("select rank_percentile(cast(null as double),0.9)").isNullAt(0))
      require(one("select rank_percentile(id,0.5) from range(0)").isNullAt(0))
      require(one("select rank_percentile(id+9007199254740992L,0.5) from range(2,5)").getLong(0)==9007199254740995L)
      require(one("select rank_percentile(cast(v as decimal(18,2)),0.5) from values (1.21),(1.32),(9.99) as t(v)").getDecimal(0).toPlainString=="1.32")
      require(one("select rank_percentile(date'2026-01-02',0.5)").getDate(0).toString=="2026-01-02")
      require(one("select rank_percentile(timestamp'2026-01-02 03:04:05',0.5)").getTimestamp(0).toString.startsWith("2026-01-02 03:04:05"))
      require(one("select rank_percentile(cast(v as float),1D) from values (0D),(cast('NaN' as double)) as t(v)").getFloat(0).isNaN)
      require(one("select rank_percentile(cast(v as double),0D) from values (1D),(cast('-Infinity' as double)) as t(v)").getDouble(0)==Double.NegativeInfinity)
      for(expr<-Seq("rank_percentile(id,1.5)","rank_percentile(id,0.5,0)","rank_percentile(id,id)","rank_percentile(cast(id as decimal(32,4)),0.5)","rank_percentile(id,cast('NaN' as double))")){
        var failed=false
        try spark.sql(s"select $expr from range(4)").collect()
        catch {case _:org.apache.spark.sql.AnalysisException=>failed=true}
        require(failed,expr)
      }
      val ps=Array(0.0,.01,.5,.95,.99,1.0)
      val pp=ps.map(_.toString+"D").mkString("array(",",",")")
      println("spark,kind,P,N,groups,A,rep,engine,elapsed_ns,max_rank_distance,violations")
      def compare(kind:String,p:Int,n:Int,groups:Int,a:Int,reps:Int):Unit={
        val expr=kind match{
          case "cyclic"=>s"cast((id % ${n/p}) * $p + floor(id/${n/p}) as double)"
          case "random"=>"rand(73)"
          case "grouped"=>"rand(161)"
          case "few"=>"rand(77)"
        }
        val df=spark.range(0L,n.toLong,1L,p).selectExpr(s"cast(id % $groups as int) as g",expr+" as v").cache()
        df.createOrReplaceTempView("bench_data")
        require(df.count()==n)
        val truth=Array.fill(groups)(new Array[Double](n/groups))
        val counts=new Array[Int](groups)
        df.collect().foreach{ r =>
          val g=r.getInt(0);truth(g)(counts(g))=r.getDouble(1);counts(g)+=1
        }
        truth.foreach(t=>Arrays.sort(t))
        val queries=Seq("percentile_approx","rank_percentile").map{ f =>
          val query=if(groups==1)s"select 0 as g, $f(v,$pp,$a) as q from bench_data"
                    else s"select g, $f(v,$pp,$a) as q from bench_data group by g"
          val plan=spark.sql(query).queryExecution.executedPlan.toString
          require(plan.contains(f) && plan.contains("Exchange"),plan)
          query
        }
        for(rep <- -1 until reps;k <- 0 to 1) {
          val m=(k+rep+1)%2
          val start=System.nanoTime()
          val got=spark.sql(queries(m)).collect()
          val ns=System.nanoTime()-start
          require(got.length==groups)
          var violations=0;var maxDist=0.0
          got.foreach{ row =>
            val values=truth(row.getInt(0));val ranks=row.getSeq[Double](1)
            val len=values.length
            require(ranks.size==ps.length)
            for(i<-ps.indices) {
              val v=ranks(i); val pr=ps(i)
              val l=Bench.edge(values,v,false)+1;val u=Bench.edge(values,v,true)
              require(l<=u)
              maxDist=math.max(maxDist,math.max(l-pr*len,pr*len-u))
              if(l>math.ceil((pr+1.0/a)*len) || u<math.floor((pr-1.0/a)*len))violations+=1
            }
          }
          if(m==1) require(violations==0)
          if(rep>=0) println(Seq(spark.version,kind,p,n,groups,a,rep,if(m==0)"spark" else "rankmerge",ns,maxDist,violations).mkString(","))
        }
        df.unpersist(true)
        spark.catalog.dropTempView("bench_data")
      }
      compare("random",64,320000,1,10000,reps)
      compare("grouped",16,640000,8,10000,reps)
      compare("few",4,320000,1,100,reps)
    } finally spark.stop()
  }
}
