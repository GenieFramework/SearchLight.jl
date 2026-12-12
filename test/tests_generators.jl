@testset "Generators" begin

  @safetestset "New resource" begin
    using SearchLight

    SearchLight.Generator.newresource("Foo")

    @test isfile(joinpath("app", "resources", "foos", "Foos.jl")) == true

    @test isdir(joinpath("db", "migrations")) == true
    # @test occursin("_create_table_foos.jl", Base.Filesystem.readdir(joinpath("db", "migrations"))[1]) == true
    # @test length(SearchLight.Migrations.downed_migrations()) == 1


    @test isfile(joinpath("app", "resources", "foos", "FoosValidator.jl")) == true

    @test isfile(joinpath("test", "foos_test.jl")) == true


  end;

  @safetestset "Default model template" begin
    using SearchLight

    @test SearchLight.Generator.FileTemplates.newmodel("Foo") == """
    module Foos

    import SearchLight: AbstractModel, DbId
    import Base: @kwdef

    export Foo

    @kwdef mutable struct Foo <: AbstractModel
      id::DbId = DbId()
    end

    end
    """
  end;

  @safetestset "New resource without pluralization" begin
    using SearchLight

    mktempdir() do dir
      cd(dir) do
        SearchLight.Generator.newresource("Book", pluralize = false)

        model_file = joinpath("app", "resources", "book", "BookModel.jl")

        @test isfile(model_file) == true
        @test isfile(joinpath("app", "resources", "book", "BookValidator.jl")) == true
        @test isdir(joinpath("app", "resources", "books")) == false
        @test occursin("module BookValidator", read(joinpath("app", "resources", "book", "BookValidator.jl"), String)) == true
        @test occursin("Main.UserApp.BookModel", read(joinpath("test", "book_test.jl"), String)) == true

        m = Module()
        Base.include(m, abspath(model_file))
        Core.eval(m, :(using .BookModel))

        @test Core.eval(m, :Book) isa DataType
        @test Core.eval(m, :Book) <: SearchLight.AbstractModel
      end
    end
  end;

  @safetestset "New resource with identical singular and plural" begin
    using SearchLight

    mktempdir() do dir
      cd(dir) do
        SearchLight.Generator.newresource("Fish")

        model_file = joinpath("app", "resources", "fish", "FishModel.jl")

        @test isfile(model_file) == true
        @test isfile(joinpath("app", "resources", "fish", "FishValidator.jl")) == true
        @test occursin("Main.UserApp.FishModel", read(joinpath("test", "fish_test.jl"), String)) == true

        m = Module()
        Base.include(m, abspath(model_file))
        Core.eval(m, :(using .FishModel))

        @test Core.eval(m, :Fish) isa DataType
        @test Core.eval(m, :Fish) <: SearchLight.AbstractModel
      end
    end
  end;

end;