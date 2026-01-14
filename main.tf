provider "aws" {
    region = "us-east-1"
}

# Buscar automáticamente la AMI válida
data "aws_ami" "amazon_linux" {
  most_recent = true

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  owners = ["amazon"]
}

# Create S3 Bucket
resource "aws_s3_bucket" "bucket_demo" {
    bucket = "walter-terraform-demo-1234"

    tags = {
        Name = "Walter Terraform Demo Bucket"
    }
}

# Create VPC
resource "aws_vpc" "lab_vpc" {
    cidr_block = "10.0.0.0/16"
    enable_dns_support = true
    enable_dns_hostnames = true
}

# Create Internet Gateway
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab_vpc.id
}

# Create Route Table
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.lab_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

# Create Subnets
resource "aws_subnet" "public_1" {
    vpc_id =  aws_vpc.lab_vpc.id
    cidr_block = "10.0.1.0/24"
    availability_zone = "us-east-1a"
    map_public_ip_on_launch = true
}

resource "aws_subnet" "public_2" {
    vpc_id = aws_vpc.lab_vpc.id
    cidr_block = "10.0.2.0/24"
    availability_zone = "us-east-1b"
    map_public_ip_on_launch = true
}

resource "aws_subnet" "private_1" {
    vpc_id = aws_vpc.lab_vpc.id
    cidr_block = "10.0.3.0/24"
    availability_zone = "us-east-1a"
}

resource "aws_subnet" "private_2" {
    vpc_id = aws_vpc.lab_vpc.id
    cidr_block = "10.0.4.0/24"
    availability_zone = "us-east-1b"
}

# Create DB Subnet Group for RDS Instances
resource "aws_db_subnet_group" "rds" {
    name = "rds_subnet_group"
    subnet_ids = [
        aws_subnet.private_1.id,
        aws_subnet.private_2.id
    ]

    tags = {
        Name = "RDS Subnet Group"
    }
  
}

# Create DB Subnet Group for RDS MariaDB Instance
resource "aws_db_subnet_group" "rds-mariadb" {
    name = "rds_subnet_group_mariadb"
    subnet_ids = [
        aws_subnet.public_1.id,
        aws_subnet.public_2.id
    ]

    tags = {
        Name = "RDS Subnet Group MariaDB"
    }
  
}

# Create Security Groups for RDS Instances MYSQL and MariaDB
resource "aws_security_group" "rds-sg-mysql" {
  name   = "rds-sg-mysql"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "rds-sg-mariadb" {
  name = "rds-sg-mariadb"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port = 3306
    to_port = 3306
    protocol = "tcp"
    cidr_blocks = ["192.168.102.119/32"]
  }

  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
}

# Create MySQL RDS Instance
resource "aws_db_instance" "mysql_db" {
    identifier = "mysql-db-demo"
    allocated_storage = 20
    engine = "mysql"
    engine_version = "8.0"
    instance_class = "db.t3.micro"

    db_name = "appdb"
    username = "admin"
    password = "admin123456!"
    db_subnet_group_name = aws_db_subnet_group.rds.name
    vpc_security_group_ids = [aws_security_group.rds-sg-mysql.id]
    skip_final_snapshot = true
  
}

# Create MariaDB RDS Instance
resource "aws_db_instance" "mariadb_db" {
  identifier = "mariadb-db-demo"
  allocated_storage = 20
  engine = "mariadb"
  engine_version = "10.6"
  instance_class = "db.t3.micro"

  publicly_accessible = true
  db_name = "app_db_mariadb"
  username = "admin"
  password = "admin123456!"
  db_subnet_group_name = aws_db_subnet_group.rds-mariadb.name
  vpc_security_group_ids = [aws_security_group.rds-sg-mariadb.id]
  
}

/* resource "aws_route_table_association" "public_1_assoc" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "public_2_assoc" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public_rt.id
}


resource "aws_security_group" "sg_alb" {
  name   = "sg_alb"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


resource "aws_alb" "app_alb" {
  name               = "app-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.sg_alb.id]
  subnets            = [
    aws_subnet.public_1.id,
    aws_subnet.public_2.id
  ]
}

resource "aws_lb_target_group" "lb_target_group" {
    name = "lb-target-group"
    port = 80
    protocol = "HTTP"
    vpc_id = aws_vpc.lab_vpc.id
}

resource "aws_lb_listener" "lb_listener" {
    load_balancer_arn = aws_alb.app_alb.arn
    port              = "80"
    protocol          = "HTTP"

    default_action {
        type             = "forward"
        target_group_arn = aws_lb_target_group.lb_target_group.arn
    }
  
}

resource "aws_security_group" "web_sg" {
  name   = "web_sg"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.sg_alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web_server_alb" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  subnet_id = aws_subnet.public_1.id
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  user_data = <<-EOF
              #!/bin/bash
              yum install -y httpd
              systemctl start httpd
              echo "Hola desde Terraform + ALB" > /var/www/html/index.html
              EOF
}

resource "aws_lb_target_group_attachment" "app_attachment" {
    target_group_arn = aws_lb_target_group.lb_target_group.arn
    target_id        = aws_instance.web_server_alb.id
    port             = 80
  
}

output "alb_dns" {
    value = aws_alb.app_alb.dns_name
}
 */