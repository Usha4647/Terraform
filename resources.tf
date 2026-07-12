#1.Create the main VPC
resource "aws_vpc" "main_vpc" {
    cidr_block = var.vpc_cidr
    enable_dns_support = "true"
    enable_dns_hostnames = "true"
    tags = {
      name = "Two Tier Architecture VPC"
    }
  
}

#2.Create an Internet Gateway
resource "aws_internet_gateway" "igw" {
    vpc_id = aws_vpc.main_vpc.id
    tags = {
      name = "Main Gateway"
    }
  
}

#3.Create the two public subnets and private subnets
resource "aws_subnet" "pub_sub1" {
   vpc_id = aws_vpc.main_vpc.id
   cidr_block = var.public_subnet_cidrs[0]
   availability_zone = var.availability_zones[0]
tags = {
  name = "public subnet1"
}
  
}

resource "aws_subnet" "priv_sub1" {
    vpc_id = aws_vpc.main_vpc.id
    cidr_block = var.priv_subnet_cidrs[0]
    availability_zone = var.availability_zones[0]
    tags = {
      name = "private subnet1"
    }
  
}

resource "aws_subnet" "pub_sub2" {
    vpc_id = aws_vpc.main_vpc.id
    cidr_block = var.public_subnet_cidrs[1]
    availability_zone = var.availability_zones[1] 
    tags = {
      name = "public subnet 2"
    }

}


resource "aws_subnet" "priv_sub2" {
    vpc_id = aws_vpc.main_vpc.id
    cidr_block = var.public_subnet_cidrs[1]
    availability_zone = var.availability_zones[1]
    tags = {
        name = "private subnet2"
    }  
}

#4.Creta public route table - One public RT is enough for both the public subnets as they share same routing logic
resource "aws_route_table" "public_rt" {
    vpc_id = aws_vpc.main_vpc.id
    route  {
        cidr_block = "0.0.0.0/0"
        gateway_id = aws_internet_gateway.igw.id
    }

    tags = {
      name = "Public Route Table1"
    }
  
}

#5.Associate both the public subnets to same public_rt.action
resource "aws_route_table_association" "pub_rt_association1" {
    subnet_id = aws_subnet.pub_sub1.id
    route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "pub_rt_association2" {
    subnet_id = aws_route_table.public_rt.id
    route_table_id = aws_route_table.public_rt.id
  
}

#6. Security Groupps for the ALB and Web
#ALB Security Group
resource "aws_security_group" "alb_sg" {
    name = "alb_sg"
    vpc_id = aws_vpc.main_vpc.id

    ingress  {
        from_port = 80
        to_port = 80
        protocol = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    egress  {
        from_port = 0
        to_port = 0
        protocol = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }

}

#Web server Security Group

resource "aws_security_group" "web_sg" {
    name = "web_sg"
    vpc_id = aws_vpc.main_vpc.id

    ingress  {
        from_port = 80
        to_port  = 80
        protocol = "tcp"
        cidr_blocks = [ "0.0.0.0/0" ] 
    }
    egress  {
        from_port = 0
        to_port = 0
        protocol = "-1"
        cidr_blocks = [ "0.0.0.0/0" ] 
        
      }
}

# Database Security Group
resource "aws_security_group" "db_sg" {
  name        = "database-sg"
  vpc_id      = aws_vpc.main_vpc.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }
 egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

#7. Application Load Balancer
resource "aws_lb" "app_lb" {
    name = "application-loadbalancer"
    internal = true
    load_balancer_type = "application"
    security_groups = [aws_security_group.alb_sg.id]
    subnets = [aws_subnet.pub_sub1.id , aws_subnet.pub_sub2.id]
  
}

resource "aws_alb_target_group" "web_tg" {
    name = "web-serves-tag"
    port = 80
    protocol = "HTTP"
    vpc_id = aws_vpc.main_vpc.id
health_check {
    path                = "/"
    port                = "80"
    protocol            = "HTTP"
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}


resource "aws_lb_listener" "listener" {
    load_balancer_arn = aws_lb.app_lb.arn
    port = 80
    protocol = "HTTP"
    default_action {
    type             = "forward"
    target_group_arn = aws_alb_target_group.web_tg.arn
  }
  
}

# 8. WEB TIER COMPUTING (EC2 INSTANCES)
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-202*-x86_64"]
  }
}

#Instance-1 (public subnet)
resource "aws_instance" "web_01" {
    ami = data.aws_ami.amazon_linux.id
    instance_type = var.instance_type
    subnet_id = aws_subnet.pub_sub1.id
    vpc_security_group_ids = [aws_security_group.web_sg.id]
    user_data              = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y httpd
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Hello from Instance-1</h1>" > /var/www/html/index.html
              EOF
  tags = { Name = "Instance-1" }

  
}

#Instance-2 (publci subnet2)
resource "aws_instance" "web_02" {
    ami = data.aws_ami.amazon_linux.id
    instance_type = var.instance_type
    subnet_id = aws_subnet.pub_sub2.id
    vpc_security_group_ids = [aws_security_group.web_sg.id]
    user_data =  <<-EOF
        #!/bin/bash
        dnf update -y
        dnf install -y httpd
        systemctl start httpd
        systemctl enable httpd
        echo "<h1>Hello from Instance-2</h1>" > /var/www/html/index.html
        EOF

    tags = {
      name = "Instance-2"
    }

}

#9.Attach the Instances to the ALB Target group
resource "aws_lb_target_group_attachment" "attach-01" {
    target_group_arn = aws_alb_target_group.web_tg.arn
    target_id = aws_instance.web_01.id
    port = 80
  
}

resource "aws_lb_target_group_attachment" "attach-02" {
  target_group_arn = aws_alb_target_group.web_tg.arn
  target_id = aws_instance.web_02.id
  port = 80
  
}

# 10. DATA TIER (AMAZON RDS MYSQL)
# ==========================================
resource "aws_db_subnet_group" "db_subnet" {
  name       = "two-tier-db-subnet-group"
  subnet_ids = [aws_subnet.priv_sub1.id, aws_subnet.priv_sub2.id]
  tags       = { Name = "DB Subnet Group" }
}

resource "aws_db_instance" "mysql" {
  allocated_storage      = var.db_storage
  db_name                = var.db_name
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  username               = var.db_user
  password               = var.db_password
  parameter_group_name   = "default.mysql8.0"
  db_subnet_group_name   = aws_db_subnet_group.db_subnet.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  skip_final_snapshot    = true
}

# 11. OUTPUTS
# ==========================================
output "load_balancer_url" {
  description = "Access your live environment via this URL"
  value       = aws_lb.app_lb.dns_name
}


