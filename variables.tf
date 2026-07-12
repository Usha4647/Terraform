variable "aws_region" {
    type = "string"
    description = "the aws region to deploy the respurces into"
    default = "us-east-1"
  
}

variable "vpc_cidr" {
    type = "string"
    description = "The cidr block for the vpc"
    default = "10.0.0.0/16"
  
}

variable "public_subnet_cidrs" {
    type = list(string)
    description = "The cidrs for public subnet 1 and 2"
  
}

variable "priv_subnet_cidrs" {
    type = list(string)
    description = "The cidr blocks for private subnets 1 and 2"
  
}

variable "availability_zones" {
    type = list(string)
    description = "Availability zones for the subnets"
  
}

variable "instance_type" {
  type        = string
  description = "EC2 instance size for the web tier"
  default     = "t3.micro"
}

variable "db_storage" {
    type = number
    description = "storage assigned to the DB"
    default = 20
  
}

variable "db_name" {
    type = string
    description = "name of the database created inside the instance"
  
}

variable "db_user" {
  type        = string
  description = "Master username for the RDS instance"
}

variable "db_password" {
  type        = string
  description = "Master password for the RDS instance"
  sensitive   = true # Prevents the password from printing to the console screen
}