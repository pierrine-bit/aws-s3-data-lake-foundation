# Registers the seed CSV under raw/test_customers/ as an external table,
# queryable via Athena: SELECT * FROM raw_data.test_customers;

resource "aws_glue_catalog_database" "raw_data" {
  name = "raw_data"
}

resource "aws_glue_catalog_table" "test_customers" {
  name          = "test_customers"
  database_name = aws_glue_catalog_database.raw_data.name
  table_type    = "EXTERNAL_TABLE"
  depends_on    = [aws_s3_object.test_customers]

  parameters = {
    "classification"         = "csv"
    "skip.header.line.count" = "1"
  }

  storage_descriptor {
    location      = "s3://${aws_s3_bucket.data_lake.id}/raw/test_customers/"
    input_format  = "org.apache.hadoop.mapred.TextInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.serde2.lazy.LazySimpleSerDe"
      parameters = {
        "field.delim" = ","
      }
    }

    columns {
      name = "customer_id"
      type = "string"
    }
    columns {
      name = "name"
      type = "string"
    }
    columns {
      name = "email"
      type = "string"
    }
    columns {
      name = "signup_date"
      type = "string"
    }
    columns {
      name = "region"
      type = "string"
    }
  }
}
