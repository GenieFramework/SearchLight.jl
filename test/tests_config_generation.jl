@safetestset "Create new config file" begin

#===============================================================================

  using SearchLight
  using YAML

  workdir = pwd()
  testdir = mktempdir()
  cd(testdir)

  @testset "Create config without explicit arguments" begin
    SearchLight.Generator.newconfig()
    @test isdir(joinpath(testdir, SearchLight.DB_PATH)) == true
    @test isfile(joinpath(testdir, SearchLight.DB_PATH, SearchLight.SEARCHLIGHT_DB_CONFIG_FILE_NAME)) == true
  end;

  @testset "Create config with custom file name" begin
    filename = "db.yml"
    SearchLight.Generator.newconfig(filename = filename)
    @test isfile(joinpath(testdir, SearchLight.DB_PATH, filename)) == true
  end;

  @testset "Create config with custom path and filename" begin
    filename = "db.yml"
    filepath = joinpath("foo", "bar", "baz")
    SearchLight.Generator.newconfig(filepath, filename = filename)
    @test isfile(joinpath(testdir, filepath, filename)) == true
  end;

  @testset "Create config in current dir" begin
    filename = "db.yml"
    filepath = "."
    SearchLight.Generator.newconfig(filepath, filename = filename)
    @test isfile(joinpath(testdir, filepath, filename)) == true
  end;

  cd(workdir)
end;

@safetestset "Adapter config properties" begin
  workdir = pwd()
  testdir = mktempdir()
  cd(testdir)

  @safetestset "Default adapter is MySQL" begin
    using SearchLight
    using YAML

    SearchLight.Generator.newconfig(".")
    db_conn_data = YAML.load(open(SearchLight.SEARCHLIGHT_DB_CONFIG_FILE_NAME))

    @test isa(db_conn_data, Dict) == true
    @test haskey(db_conn_data, SearchLight.config.app_env) == true
    @test haskey(db_conn_data[SearchLight.config.app_env], "adapter") == true
    @test db_conn_data[SearchLight.config.app_env]["adapter"] == "MySQL"
    @test haskey(db_conn_data[SearchLight.config.app_env], "port") == true
    @test db_conn_data[SearchLight.config.app_env]["port"] == 3306
  end;

  cd(workdir)

=#

end

@safetestset "Config file is left alone when no adapter is loaded" begin
  using SearchLight
  import SearchLight.Generator.FileTemplates

  if isempty(methods(FileTemplates.adapter_default_config))
    workdir = pwd()
    cd(mktempdir())

    try
      @test_throws MethodError SearchLight.Generator.newconfig()
      @test ispath(SearchLight.DB_PATH) == false

      mkpath(SearchLight.DB_PATH)
      filepath = joinpath(SearchLight.DB_PATH, SearchLight.SEARCHLIGHT_DB_CONFIG_FILE_NAME)
      write(filepath, "env: dev\n")

      @test_throws MethodError SearchLight.Generator.newconfig()
      @test read(filepath, String) == "env: dev\n"
    finally
      cd(workdir)
    end
  else
    @test_skip "a database adapter is already loaded"
  end
end;


@safetestset "Generated config file can be loaded" begin
  using SearchLight
  import SearchLight.Generator.FileTemplates

  isempty(methods(FileTemplates.adapter_default_config)) &&
    @eval FileTemplates.adapter_default_config() = """
    env: $(SearchLight.config.app_env)

    $(SearchLight.config.app_env):
      adapter:  Stub
      database: db/stub
    """

  workdir = pwd()
  cd(mktempdir())

  try
    SearchLight.Generator.newconfig()
    filepath = joinpath(SearchLight.DB_PATH, SearchLight.SEARCHLIGHT_DB_CONFIG_FILE_NAME)

    @test count(startswith("env:"), readlines(filepath)) == 1

    conn_info = SearchLight.Configuration.load(filepath)

    @test haskey(conn_info, "adapter") == true
    @test conn_info["config"]["log_queries"] == true
    @test conn_info["config"]["log_level"] == ":debug"
  finally
    cd(workdir)
  end
end;
