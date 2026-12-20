package org.apache.spark.sql.rankmerge

import org.apache.spark.sql.SparkSessionExtensions
import org.apache.spark.sql.catalyst.{FunctionIdentifier,InternalRow}
import org.apache.spark.sql.catalyst.analysis.TypeCheckResult
import org.apache.spark.sql.catalyst.expressions.{Expression,ExpressionInfo,ImplicitCastInputTypes,Literal}
import org.apache.spark.sql.catalyst.expressions.aggregate.{ApproximatePercentile,TypedImperativeAggregate}
import org.apache.spark.sql.catalyst.trees.TernaryLike
import org.apache.spark.sql.catalyst.util.{ArrayData,GenericArrayData}
import org.apache.spark.sql.types._
import _root_.rankmerge.RankSketch

/** Separately named aggregate. The built-in aggregate supplies only type coercion and analysis checks. */
case class RankPercentile(child:Expression, probs:Expression, acc:Expression,
    override val mutableAggBufferOffset:Int=0, override val inputAggBufferOffset:Int=0)
    extends TypedImperativeAggregate[RankSketch] with ImplicitCastInputTypes with TernaryLike[Expression] {
  override def first:Expression=child
  override def second:Expression=probs
  override def third:Expression=acc
  override def prettyName:String="rank_percentile"
  override def nullable:Boolean=true
  private def reference = new ApproximatePercentile(child,probs,acc)
  override def inputTypes:Seq[AbstractDataType]=reference.inputTypes
  private lazy val accuracy=acc.eval().asInstanceOf[Number].intValue()
  private lazy val isArray=probs.dataType.isInstanceOf[ArrayType]
  private lazy val requested:Array[Double]=probs.eval() match {
    case a:ArrayData => a.toDoubleArray()
    case p:Double => Array(p)
  }
  override def checkInputDataTypes():TypeCheckResult={
    val check=reference.checkInputDataTypes()
    if(check.isFailure) check
    else if(requested.exists(_.isNaN)) TypeCheckResult.TypeCheckFailure("rank_percentile: NaN probability")
    else child.dataType match {
      case d:DecimalType if d.precision>18 =>
        TypeCheckResult.TypeCheckFailure("rank_percentile supports decimals up to precision 18. Choose an explicit input cast.")
      case _ => check
    }
  }
  override def dataType:DataType=if(isArray) ArrayType(child.dataType,false) else child.dataType
  override def createAggregationBuffer():RankSketch=new RankSketch(accuracy)
  override def update(s:RankSketch,row:InternalRow):RankSketch={
    val v=child.eval(row)
    if(v!=null) v match {
      case x:java.lang.Double => s.addDouble(x.doubleValue)
      case x:java.lang.Float => s.addDouble(x.doubleValue)
      case x:Decimal => s.addKey(x.toUnscaledLong)
      case x:Number => s.addKey(x.longValue)
      case _ => throw new IllegalArgumentException("unsupported key type: "+child.dataType)
    }
    s
  }
  override def merge(a:RankSketch,b:RankSketch):RankSketch=a.merge(b)
  private def outputValue(v:Long):Any=child.dataType match {
    case DoubleType => RankSketch.decodeDouble(v)
    case FloatType => RankSketch.decodeDouble(v).toFloat
    case ByteType => v.toByte
    case ShortType => v.toShort
    case IntegerType | DateType | _:YearMonthIntervalType => v.toInt
    case d:DecimalType => Decimal(v,d.precision,d.scale)
    case _ => v // longs, timestamp, timestamp_ntz, day-time interval, time
  }
  override def eval(s:RankSketch):Any={
    if(s.count==0 || requested.isEmpty) null
    else {
      val values=s.keys(requested)
      if(isArray) new GenericArrayData(values.map(outputValue)) else outputValue(values(0))
    }
  }
  override def serialize(s:RankSketch):Array[Byte]=s.toBytes
  override def deserialize(bytes:Array[Byte]):RankSketch=RankSketch.fromBytes(bytes)
  override def withNewMutableAggBufferOffset(v:Int):RankPercentile=copy(mutableAggBufferOffset=v)
  override def withNewInputAggBufferOffset(v:Int):RankPercentile=copy(inputAggBufferOffset=v)
  override protected def withNewChildrenInternal(x:Expression,y:Expression,z:Expression):RankPercentile=
    copy(child=x,probs=y,acc=z)
}
class RankMergeExtension extends (SparkSessionExtensions => Unit) with Serializable {
  override def apply(extensions:SparkSessionExtensions):Unit={
    val name="rank_percentile"
    extensions.injectFunction((FunctionIdentifier(name),new ExpressionInfo(classOf[RankPercentile].getName,name),
      (xs:Seq[Expression])=>{
        require(xs.length==2 || xs.length==3, "rank_percentile(value, probability_or_array [, accuracy])")
        RankPercentile(xs.head,xs(1),if(xs.length==3)xs(2) else Literal(10000))
      }))
  }
}
