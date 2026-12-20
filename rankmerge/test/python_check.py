import os
from pathlib import Path
import pyspark
from pyspark.sql import SparkSession
from rankmerge import percentile_approx,approx_quantile
import sys, time, bisect, math

root=Path(__file__).resolve().parents[1]
jar=next((root/'dist').glob('*-'+pyspark.__version__+'.jar'))
spark=(SparkSession.builder.master("local[2]").appName("RankMerge Python")
       .config("spark.jars",str(jar)).config("spark.ui.enabled","false")
       .config("spark.sql.shuffle.partitions","3")
       .config("spark.sql.extensions","org.apache.spark.sql.rankmerge.RankMergeExtension")
       .getOrCreate())
spark.sparkContext.setLogLevel("ERROR")
try:
    df=spark.sql("select * from values (1D,3), (2D,4), (3D,1), (cast('NaN' as double),2), (null,5) as t(x,y)")
    assert approx_quantile(df,"x",[0,.5,1],.01)==[1.,2.,3.]
    assert approx_quantile(df,["x","y"],[0,.5,1],0)==[[1.,2.,3.],[1.,3.,5.]]
    assert approx_quantile(df.where("1=0"),["x","y"],[.5],.01)==[[],[]]
    assert df.agg(percentile_approx("y",.5)).first()[0]==3
    assert df.agg(percentile_approx("y",[.5,1])).first()[0]==[3,5]
    assert df.agg(percentile_approx("y",[])).first()[0] is None
    res=approx_quantile(spark.range(0,130007,1,11),"id",[.5,.99],.001)
    assert abs(res[0]+1-130007*.5)<132 and abs(res[1]+1-130007*.99)<132
    print("PASS",spark.version,"python wrapper, SQL registration, nulls, NaN filtering, exact mode and multi-partition query")
    if "--bench" in sys.argv:
        p,n,groups=37,510073,16
        d=spark.range(0,n,1,p).selectExpr("cast(floor(16*pow(rand(53),2)) as int) as g","rand(73) as v").cache()
        d.createOrReplaceTempView("uneven")
        assert d.count()==n
        ordered=[[] for _ in range(groups)]
        for g,v in d.collect():
            ordered[g].append(v)
        for xs in ordered:xs.sort()
        print("GROUPS",*[len(xs) for xs in ordered])
        print("spark,kind,P,N,groups,A,rep,engine,elapsed_ns,max_rank_distance,violations",flush=True)
        ps=[0,.01,.5,.95,.99,1]
        for rep in range(-1,5):
            for j in range(2):
                k=(rep+j+1)%2
                op=["percentile_approx","rank_percentile"][k]
                started=time.perf_counter_ns()
                rows=spark.sql(f"select g, {op}(v,array(0D,.01D,.5D,.95D,.99D,1D),10000) from uneven group by g").collect()
                elapsed=time.perf_counter_ns()-started
                bad=0
                miss=0
                assert len(rows)==groups
                for g,vs in rows:
                    xs=ordered[g]
                    m=len(xs)
                    assert len(vs)==len(ps)
                    for q,x in zip(ps,vs):
                        l=bisect.bisect_left(xs,x)+1
                        r=bisect.bisect_right(xs,x)
                        assert l<=r
                        miss=max(miss,l-m*q,m*q-r)
                        bad+=l>math.ceil(m*(q+.0001)) or r<math.floor(m*(q-.0001))
                if k:assert bad==0
                if rep>=0:print(spark.version,"uneven",p,n,groups,10000,rep,["spark","rankmerge"][k],elapsed,miss,bad,sep=",",flush=True)
        d.unpersist(True)
finally:
    spark.stop()
