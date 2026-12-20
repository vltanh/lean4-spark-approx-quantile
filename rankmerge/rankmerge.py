"""PySpark convenience functions. Install the JVM extension before creating the session."""
from fractions import Fraction
from math import isfinite
from pyspark.sql import functions as F

def percentile_approx(column, percentage, accuracy=10000):
    """Column expression with the SQL input type preserved. Include NaNs in the SQL order."""
    if not isinstance(accuracy, int) or isinstance(accuracy, bool) or not (1<=accuracy<=2147483647):
        raise ValueError("accuracy must be an integer in [1, 2147483647]")
    col=F.col(column) if isinstance(column,str) else column
    def probability(x):
        x=float(x)
        if not 0<=x<=1:
            raise ValueError("probability outside [0,1]")
        return F.lit(x)
    if isinstance(percentage,(list,tuple)):
        p=(F.array(*[probability(x) for x in percentage]) if percentage
           else F.slice(F.array(F.lit(0.0)),1,0))
    else:
        p=probability(percentage)
    return F.call_function("rank_percentile",col,p,F.lit(accuracy))

def approx_quantile(df, col, probabilities, relative_error):
    """DataFrame-style query for one column name or a list of names. Ignore nulls and NaNs.
    As in Spark's DataFrame method, returned values and the rank domain are doubles.
    """
    eps=float(relative_error)
    if not isfinite(eps) or eps<0:
        raise ValueError("relative_error must be finite and nonnegative")
    single=isinstance(col,str)
    cols=[col] if single else list(col)
    ps=[float(p) for p in probabilities]
    if not all(0<=p<=1 for p in ps):
        raise ValueError("probability outside [0,1]")
    if not cols or not ps:
        return [] if single else [[] for _ in cols]
    # If the required capacity exceeds a JVM array limit, full compaction cannot
    # occur. At Int.MaxValue only exact equal-key carries are possible.
    if eps==0:
        accuracy=2147483647
    else:
        e=Fraction(eps)
        accuracy=min(2147483647,(e.denominator+e.numerator-1)//e.numerator)
    exprs=[]
    for i,name in enumerate(cols):
        v=F.col(name).cast("double")
        valid=F.when(~F.isnan(v),v)
        exprs.append(percentile_approx(valid,ps,accuracy).alias("_rm_"+str(i)))
    row=df.agg(*exprs).first()
    answers=[list(a) if a is not None else [] for a in row]
    return answers[0] if single else answers
